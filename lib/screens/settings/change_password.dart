import 'package:flutter/material.dart';

import '../../auth_page.dart';
import '../../database/account.dart';
import '../../services/app_errors.dart';

class ChangePasswordScreen extends StatefulWidget {
  final Account account;

  const ChangePasswordScreen({super.key, required this.account});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _saving = false;
  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  @override
  void dispose() {
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  String? _validateCurrentPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Current password is required.';
    }
    return null;
  }

  String? _validateNewPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'New password is required.';
    }
    if (!RegExp(r'^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)[A-Za-z\d]{8,20}$')
        .hasMatch(value)) {
      return 'Use 8-20 letters and numbers with uppercase, lowercase, and a number.';
    }
    if (value == _currentPasswordController.text) {
      return 'New password must be different from the current password.';
    }
    return null;
  }

  String? _validateConfirmation(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please confirm your new password.';
    }
    if (value != _newPasswordController.text) {
      return 'Passwords do not match.';
    }
    return null;
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: AppErrorMessage(message),
        backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
      ),
    );
  }

  Future<void> _changePassword() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    try {
      final changed = await widget.account.changePassword(
        currentPassword: _currentPasswordController.text,
        newPassword: _newPasswordController.text,
      );
      if (!mounted) return;
      if (changed) {
        _currentPasswordController.clear();
        _newPasswordController.clear();
        _confirmPasswordController.clear();
        _formKey.currentState!.reset();
        _showMessage('Password changed successfully.');
      } else {
        _showMessage(
          formatAppError(
            code: AppErrorCodes.accountUpdate,
            message: 'Current password is incorrect or the account could not be updated.',
          ),
          isError: true,
        );
      }
    } catch (error) {
      if (mounted) {
        _showMessage(
          formatAppError(
            code: AppErrorCodes.accountUpdate,
            message: 'Unable to change your password.',
            error: error,
          ),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Change password')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  AuthFormCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AuthTextField(
                          controller: _currentPasswordController,
                          label: 'Current password',
                          hint: 'Enter current password',
                          obscureText: _obscureCurrent,
                          textInputAction: TextInputAction.next,
                          validator: _validateCurrentPassword,
                          suffixIcon: IconButton(
                            onPressed: () {
                              setState(
                                () => _obscureCurrent = !_obscureCurrent,
                              );
                            },
                            icon: Icon(
                              _obscureCurrent
                                  ? Icons.visibility
                                  : Icons.visibility_off,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        AuthTextField(
                          controller: _newPasswordController,
                          label: 'New password',
                          hint: 'Enter new password',
                          helperText: '8-20 characters: uppercase, lowercase, and a number.',
                          obscureText: _obscureNew,
                          textInputAction: TextInputAction.next,
                          validator: _validateNewPassword,
                          suffixIcon: IconButton(
                            onPressed: () {
                              setState(() => _obscureNew = !_obscureNew);
                            },
                            icon: Icon(
                              _obscureNew
                                  ? Icons.visibility
                                  : Icons.visibility_off,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        AuthTextField(
                          controller: _confirmPasswordController,
                          label: 'Confirm new password',
                          hint: 'Confirm new password',
                          obscureText: _obscureConfirm,
                          textInputAction: TextInputAction.done,
                          validator: _validateConfirmation,
                          suffixIcon: IconButton(
                            onPressed: () {
                              setState(
                                () => _obscureConfirm = !_obscureConfirm,
                              );
                            },
                            icon: Icon(
                              _obscureConfirm
                                  ? Icons.visibility
                                  : Icons.visibility_off,
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        AuthActionButton(
                          onPressed: _saving ? null : _changePassword,
                          child: _saving
                              ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text('Change password'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
