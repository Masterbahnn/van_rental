import 'package:flutter/material.dart';

import 'auth_page.dart';
import 'services/password_reset_service.dart';

class ForgotPassword extends StatefulWidget {
  const ForgotPassword({super.key});

  @override
  State<ForgotPassword> createState() => _ForgotPasswordState();
}

class _ForgotPasswordState extends State<ForgotPassword> {
  final _emailController = TextEditingController();
  final _codeController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _codeSent = false;
  bool _codeVerified = false;
  bool _busy = false;
  bool _messageIsError = false;
  String? _message;

  @override
  void dispose() {
    _emailController.dispose();
    _codeController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    final email = _emailController.text.trim();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      _showMessage('Enter a valid email address.', isError: true);
      return;
    }

    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await PasswordResetService.sendCode(email);
      if (!mounted) return;
      setState(() {
        _codeSent = true;
        _codeVerified = false;
        _codeController.clear();
        _passwordController.clear();
        _confirmPasswordController.clear();
      });
      _showMessage(
        'If an account exists for that email, a reset code has been sent.',
      );
    } catch (error) {
      _showMessage('Could not send the reset code: $error', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verifyCode() async {
    final code = _codeController.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      _showMessage('Enter the six-digit code from your email.', isError: true);
      return;
    }

    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final valid = await PasswordResetService.verifyCode(
        email: _emailController.text.trim(),
        code: code,
      );
      if (!mounted) return;
      setState(() => _codeVerified = valid);
      _showMessage(
        valid
            ? 'Code verified. Enter your new password.'
            : 'That code is incorrect or expired.',
        isError: !valid,
      );
    } catch (error) {
      _showMessage('Could not verify the code: $error', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _savePassword() async {
    final password = _passwordController.text;
    final confirmation = _confirmPasswordController.text;
    if (!RegExp(r'^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)[A-Za-z\d]{8,20}$')
        .hasMatch(password)) {
      _showMessage(
        'Password must be 8–20 letters or numbers and include uppercase, lowercase, and a number.',
        isError: true,
      );
      return;
    }
    if (password != confirmation) {
      _showMessage('Passwords do not match.', isError: true);
      return;
    }

    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await PasswordResetService.resetPassword(
        email: _emailController.text.trim(),
        code: _codeController.text.trim(),
        newPassword: password,
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Password updated'),
          content: const Text(
            'Your password has been changed. You can now log in.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) setState(() => _codeVerified = false);
      _showMessage('Could not reset the password: $error', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    setState(() {
      _message = message;
      _messageIsError = isError;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AuthPage(
      heading: 'Reset password',
      fields: [
        AuthTextField(
          controller: _emailController,
          label: 'Email',
          hint: 'Enter the email for your account',
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          textInputAction: TextInputAction.next,
        ),
        if (_codeSent) ...[
          const SizedBox(height: 8),
          AuthTextField(
            controller: _codeController,
            label: 'Email verification code',
            hint: 'Enter the six-digit code',
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            maxLength: 6,
          ),
        ],
        if (_codeVerified) ...[
          const SizedBox(height: 8),
          AuthTextField(
            controller: _passwordController,
            label: 'New password',
            hint: 'Enter your new password',
            obscureText: true,
            keyboardType: TextInputType.visiblePassword,
            autofillHints: const [AutofillHints.newPassword],
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 8),
          AuthTextField(
            controller: _confirmPasswordController,
            label: 'Confirm new password',
            hint: 'Re-enter your new password',
            obscureText: true,
            keyboardType: TextInputType.visiblePassword,
            autofillHints: const [AutofillHints.newPassword],
            textInputAction: TextInputAction.done,
          ),
        ],
        if (_message != null) ...[
          const SizedBox(height: 8),
          Text(
            _message!,
            style: TextStyle(
              color: _messageIsError
                  ? Theme.of(context).colorScheme.error
                  : Theme.of(context).colorScheme.primary,
            ),
            textAlign: TextAlign.center,
          ),
        ],
        const SizedBox(height: 12),
        AuthActionButton(
          onPressed: _busy
              ? null
              : !_codeSent
              ? _sendCode
              : !_codeVerified
              ? _verifyCode
              : _savePassword,
          child: _busy
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(
                  !_codeSent
                      ? 'Send reset code'
                      : !_codeVerified
                      ? 'Verify code'
                      : 'Save new password',
                ),
        ),
        if (_codeSent && !_codeVerified)
          TextButton(
            onPressed: _busy ? null : _sendCode,
            child: const Text('Send a new code'),
          ),
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Back to log in'),
        ),
      ],
    );
  }
}
