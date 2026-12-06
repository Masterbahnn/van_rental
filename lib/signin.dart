import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'auth_page.dart';
import 'database/account.dart';
import 'navigator.dart';
import 'services/app_background_controller.dart';
import 'services/app_errors.dart';
import 'services/rent_request_notification.dart';
import 'services/session_manager.dart';

class SignIn extends StatefulWidget {
  const SignIn({super.key});

  @override
  State<SignIn> createState() => _SignInState();
}

class _SignInState extends State<SignIn> {
  final _emailController = TextEditingController();
  final _firstnameController = TextEditingController();
  final _lastnameController = TextEditingController();
  final _contactNoController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _addressController = TextEditingController();

  String errorMessage = '';
  bool validate() {
    String email = _emailController.text;
    String firstName = _firstnameController.text;
    String lastName = _lastnameController.text;
    String contactNo = _contactNoController.text;
    String address = _addressController.text;
    String password = _passwordController.text;
    String confirmPassword = _confirmPasswordController.text;

    if (email.isEmpty ||
        firstName.isEmpty ||
        lastName.isEmpty ||
        contactNo.isEmpty ||
        address.isEmpty ||
        password.isEmpty ||
        confirmPassword.isEmpty) {
      // Show an error message or handle the validation failure
      errorMessage = 'Please fill in all the fields.';
      return false;
    } else if (!isValidPassword(password) ||
        !isValidPassword(confirmPassword)) {
      // Show an error message or handle the invalid password format
      errorMessage = 'Password must be at least 8 characters long and contain at least one uppercase letter, one lowercase letter, and one number.';
      return false;
    } else if (password != confirmPassword) {
      // Show an error message or handle the password mismatch
      errorMessage = 'Passwords do not match.';
      return false;
    } else if (!isValidEmail(email)) {
      // Show an error message or handle the invalid email format
      errorMessage = 'Please enter a valid email address.';
      return false;
    } else if (!isValidContactNumber(contactNo)) {
      // Show an error message or handle the invalid contact number format
      errorMessage = 'Please enter a valid contact number (11 digits).';
      return false;
    }

    // Proceed with sign-in logic
    return true;
  }

  bool isValidEmail(String email) {
    // Regular expression for email validation
    final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
    return emailRegex.hasMatch(email);
  }

  bool isValidContactNumber(String contactNo) {
    // Regular expression for contact number validation (11 digits)
    final contactNoRegex = RegExp(r'^\d{11}$');
    return contactNoRegex.hasMatch(contactNo);
  }

  bool isValidPassword(String password) {
    // Regular expression for password validation (at least 8 characters, one uppercase letter, one lowercase letter, and one number)
    final passwordRegex = RegExp(
      r'^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)[a-zA-Z\d]{8,}$',
    );
    return passwordRegex.hasMatch(password);
  }

  @override
  void dispose() {
    _emailController.dispose();
    _firstnameController.dispose();
    _lastnameController.dispose();
    _contactNoController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AuthPage(
      heading: 'Create account',
      fields: [
        AuthTextField(
          controller: _emailController,
          label: 'Email',
          hint: 'Enter your email here',
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.username, AutofillHints.email],
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: 8),
        AuthTextField(
          controller: _firstnameController,
          label: 'First name',
          hint: 'Enter your first name',
          keyboardType: TextInputType.text,
          autofillHints: const [AutofillHints.givenName],
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: 8),
        AuthTextField(
          controller: _lastnameController,
          label: 'Last name',
          hint: 'Enter your last name',
          keyboardType: TextInputType.text,
          autofillHints: const [AutofillHints.familyName],
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: 8),
        AuthTextField(
          controller: _contactNoController,
          label: 'Contact number',
          hint: 'Enter your contact number',
          keyboardType: TextInputType.phone,
          autofillHints: const [AutofillHints.telephoneNumber],
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: 8),
        AuthTextField(
          controller: _addressController,
          label: 'Address',
          hint: 'Enter your address',
          autofillHints: const [AutofillHints.streetAddressLine1],
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: 8),
        AuthTextField(
          controller: _passwordController,
          label: 'Password',
          hint: 'Create a password',
          obscureText: true,
          keyboardType: TextInputType.visiblePassword,
          autofillHints: const [AutofillHints.newPassword],
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: 8),
        AuthTextField(
          controller: _confirmPasswordController,
          label: 'Confirm password',
          hint: 'Re-enter your password',
          obscureText: true,
          keyboardType: TextInputType.visiblePassword,
          autofillHints: const [AutofillHints.newPassword],
          textInputAction: TextInputAction.done,
        ),
        const SizedBox(height: 12),
        AuthActionButton(
          onPressed: () async {
            if (!validate()) {
              await showDialog<void>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Error'),
                  content: Text(errorMessage),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('OK'),
                    ),
                  ],
                ),
              );
              return;
            }

            final email = _emailController.text.trim();
            final firstName = _firstnameController.text.trim();
            final lastName = _lastnameController.text.trim();
            final contactNo = _contactNoController.text.trim();
            final password = _passwordController.text;
            final address = _addressController.text.trim();
            final result = await addAccount(
              email,
              firstName,
              lastName,
              contactNo,
              password,
              address,
            );
            if (!context.mounted) return;
            if (result != 'true') {
              await showDialog<void>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Error'),
                  content: AppErrorMessage(
                    formatAppError(
                      code: AppErrorCodes.accountCreate,
                      message: 'Unable to create your account.',
                      error: result,
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('OK'),
                    ),
                  ],
                ),
              );
              return;
            }

            String? notificationWarning;
            try {
              await sendEmailNotification(
                recipient: email,
                subject: 'Welcome to Van Rental',
                body: [
                  'Hello $firstName,',
                  '',
                  'Your Van Rental account has been created successfully.',
                  'You have also been signed in automatically.',
                ].join('\n'),
              );
            } catch (error) {
              notificationWarning = formatAppError(
                code: AppErrorCodes.notification,
                message: 'The welcome email could not be sent.',
                error: error,
              );
            }

            final account = Account(
              email: email,
              firstName: firstName,
              lastName: lastName,
              contactNo: contactNo,
              address: address,
            );
            final accountResult = await account.fetchAccount(password);
            if (!context.mounted) return;
            if (accountResult != 'true') {
              await showDialog<void>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Account created'),
                  content: AppErrorMessage(
                    '${formatAppError(code: AppErrorCodes.signupAccountLoad, message: 'Your account was created, but could not be loaded.', error: accountResult)}${notificationWarning == null ? '' : '\n$notificationWarning'}',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('OK'),
                    ),
                  ],
                ),
              );
              return;
            }

            if (notificationWarning == null) {
              try {
                await account.claimFirstLoginNotification();
              } catch (error) {
                notificationWarning = formatAppError(
                  code: AppErrorCodes.notification,
                  message: 'The welcome email was sent, but first-login tracking could not be saved.',
                  error: error,
                );
              }
            }

            try {
              final accessToken = account.accessToken;
              if (accessToken == null || accessToken.isEmpty) {
                throw StateError('The API did not return a sign-in token.');
              }
              await SessionManager.saveAccessToken(accessToken);
              await SessionManager.saveAccountId(account.id);
              TextInput.finishAutofillContext(shouldSave: true);
            } catch (error) {
              if (!context.mounted) return;
              await showDialog<void>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Account created'),
                  content: AppErrorMessage(
                    formatAppError(
                      code: AppErrorCodes.signupSession,
                      message: 'Your account was created, but the sign-in session could not be saved.',
                      error: error,
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('OK'),
                    ),
                  ],
                ),
              );
              return;
            }
            if (!context.mounted) return;

            await showDialog<void>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Success'),
                content: Text(
                  notificationWarning == null
                      ? 'Account created successfully.'
                      : 'Account created, but its welcome email could not be sent.\n$notificationWarning',
                ),
                actions: [
                  TextButton(
                    onPressed: () {
                      appBackgroundController.showForAccountType(
                        account.accountType,
                      );
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(
                          builder: (context) => NaviHandler(account: account),
                        ),
                        (route) => false,
                      );
                    },
                    child: const Text('OK'),
                  ),
                ],
              ),
            );
          },
          child: const Text('Create account'),
        ),
        TextButton(
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 4),
            foregroundColor: Theme.of(context).colorScheme.onSurface,
            textStyle: const TextStyle(
              fontSize: 12,
              decoration: TextDecoration.underline,
            ),
          ),
          onPressed: () => Navigator.pop(context),
          child: const Text('Already have an account? Log in'),
        ),
      ],
    );
  }
}
