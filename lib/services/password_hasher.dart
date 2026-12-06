import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

class PasswordHasher {
  static const _prefix = 'pbkdf2_sha256';
  static const _iterations = 120000;
  static const _saltLength = 16;
  static const _keyLength = 32;

  static bool isHashed(String value) => value.startsWith('$_prefix\$');

  static String hash(String password) {
    final random = Random.secure();
    final salt = List<int>.generate(
      _saltLength,
      (_) => random.nextInt(256),
      growable: false,
    );
    final derivedKey = _deriveKey(
      utf8.encode(password),
      salt,
      _iterations,
      _keyLength,
    );
    return '$_prefix\$$_iterations\$${base64Url.encode(salt)}\$'
        '${base64Url.encode(derivedKey)}';
  }

  static bool verify(String password, String encodedHash) {
    final parts = encodedHash.split(r'$');
    if (parts.length != 4 || parts.first != _prefix) return false;

    final iterations = int.tryParse(parts[1]);
    if (iterations == null || iterations < 10000 || iterations > 1000000) {
      return false;
    }

    try {
      final salt = base64Url.decode(parts[2]);
      final expectedKey = base64Url.decode(parts[3]);
      if (salt.length != _saltLength || expectedKey.length != _keyLength) {
        return false;
      }

      final actualKey = _deriveKey(
        utf8.encode(password),
        salt,
        iterations,
        _keyLength,
      );
      return _constantTimeEquals(actualKey, expectedKey);
    } on FormatException {
      return false;
    }
  }

  static List<int> _deriveKey(
    List<int> password,
    List<int> salt,
    int iterations,
    int keyLength,
  ) {
    final hmac = Hmac(sha256, password);
    final block = <int>[...salt, 0, 0, 0, 1];
    var u = hmac.convert(block).bytes;
    final result = List<int>.from(u);

    for (var iteration = 1; iteration < iterations; iteration++) {
      u = hmac.convert(u).bytes;
      for (var index = 0; index < result.length; index++) {
        result[index] ^= u[index];
      }
    }

    return result.sublist(0, keyLength);
  }

  static bool _constantTimeEquals(List<int> first, List<int> second) {
    if (first.length != second.length) return false;
    var difference = 0;
    for (var index = 0; index < first.length; index++) {
      difference |= first[index] ^ second[index];
    }
    return difference == 0;
  }
}
