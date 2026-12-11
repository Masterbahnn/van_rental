import '../database/database.dart';

class PasswordResetService {
  static Future<void> sendCode(String email) async {
    await DatabaseApi.post('/api/auth/forgot-password', {'email': email});
  }

  static Future<bool> verifyCode({
    required String email,
    required String code,
  }) async {
    final result = await DatabaseApi.post(
      '/api/auth/verify-password-reset-code',
      {'email': email, 'code': code},
    ) as Map<String, dynamic>;
    return result['valid'] == true;
  }

  static Future<void> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    await DatabaseApi.post('/api/auth/reset-password', {
      'email': email,
      'code': code,
      'newPassword': newPassword,
    });
  }
}
