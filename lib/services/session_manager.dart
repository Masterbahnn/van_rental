import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SessionManager {
  static const _accountIdKey = 'logged_in_account_id';
  static const _accessTokenKey = 'access_token';
  static const _secureStorage = FlutterSecureStorage();

  static Future<int?> loadAccountId() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getInt(_accountIdKey);
  }

  static Future<void> saveAccountId(int accountId) async {
    if (accountId <= 0) {
      throw ArgumentError.value(accountId, 'accountId');
    }
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setInt(_accountIdKey, accountId);
    if (!saved) {
      throw StateError('The signed-in account could not be saved.');
    }
  }

  static Future<String?> loadAccessToken() =>
      _secureStorage.read(key: _accessTokenKey);

  static Future<void> saveAccessToken(String token) async {
    if (token.isEmpty) {
      throw ArgumentError.value(token, 'token');
    }
    await _secureStorage.write(key: _accessTokenKey, value: token);
  }

  static Future<void> clearAccessToken() =>
      _secureStorage.delete(key: _accessTokenKey);

  static Future<void> clear() async {
    final preferences = await SharedPreferences.getInstance();
    final removed = await preferences.remove(_accountIdKey);
    if (!removed) {
      throw StateError('The saved account could not be cleared.');
    }
  }
}
