import 'package:flutter_test/flutter_test.dart';
import 'package:van_rental/services/password_hasher.dart';

void main() {
  test('password hashes are salted and verify only the original password', () {
    final firstHash = PasswordHasher.hash('StrongPassword1');
    final secondHash = PasswordHasher.hash('StrongPassword1');

    expect(PasswordHasher.isHashed(firstHash), isTrue);
    expect(firstHash, isNot(secondHash));
    expect(PasswordHasher.verify('StrongPassword1', firstHash), isTrue);
    expect(PasswordHasher.verify('DifferentPassword1', firstHash), isFalse);
  });

  test('malformed stored hashes do not verify', () {
    expect(PasswordHasher.verify('password', r'pbkdf2_sha256$bad'), isFalse);
  });

  test('verifies a PBKDF2-HMAC-SHA-256 known-answer vector', () {
    const encodedHash =
        'pbkdf2_sha256\$10000\$c2FsdAAAAAAAAAAAAAAAAA==\$'
        'FyKZviXbb5z73k2WE72-L38simpp-Lsgm218jlGYl9g=';

    expect(PasswordHasher.verify('password', encodedHash), isTrue);
    expect(PasswordHasher.verify('passw0rd', encodedHash), isFalse);
  });
}
