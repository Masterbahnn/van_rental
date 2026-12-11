import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'auth_page.dart';
import 'database/account.dart';
import 'forgot_password.dart';
import 'navigator.dart';
import 'services/app_background_controller.dart';
import 'services/app_errors.dart';
import 'services/rent_request_notification.dart';
import 'services/session_manager.dart';
import 'signin.dart';

class Login extends StatefulWidget {
  const Login({super.key});

  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _signingIn = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submitLogin() async {
    if (_signingIn) return;
    setState(() => _signingIn = true);
    try {
      final account = Account(email: _emailController.text.trim());
      final loginResult = await account.fetchAccount(_passwordController.text);
      if (!mounted) return;
      if (loginResult != 'true') {
        final isAccountLookupError = loginResult.startsWith(
          'Error fetching account:',
        );
        final isInvalidCredentials =
            loginResult == 'Incorrect password' ||
            loginResult == 'Account not found';
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Error'),
            content: AppErrorMessage(
              formatAppError(
                code: isInvalidCredentials
                    ? AppErrorCodes.invalidCredentials
                    : AppErrorCodes.accountLookup,
                message: isInvalidCredentials
                    ? 'Email or password is incorrect.'
                    : 'Unable to verify your sign-in details.',
                error: isAccountLookupError ? loginResult : null,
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

      final accessToken = account.accessToken;
      if (accessToken == null || accessToken.isEmpty) {
        throw StateError('The API did not return a sign-in token.');
      }
      await SessionManager.saveAccessToken(accessToken);

      String? notificationWarning;
      try {
        if (await account.claimFirstLoginNotification()) {
          try {
            await sendEmailNotification(
              recipient: account.email,
              subject: 'New sign-in to your Van Rental account',
              body: [
                'Hello ${account.firstName},',
                '',
                'Your Van Rental account was signed in to successfully for the first time.',
                'If this was not you, please contact an administrator.',
              ].join('\n'),
            );
          } catch (error) {
            Object? retryError;
            try {
              await account.releaseFirstLoginNotification();
            } catch (releaseError) {
              retryError = releaseError;
            }
            notificationWarning = formatAppError(
              code: AppErrorCodes.notification,
              message: 'The first-login email could not be sent.',
              error: retryError == null
                  ? error
                  : '$error; retry marker reset failed: $retryError',
            );
          }
        }
      } catch (error) {
        notificationWarning = formatAppError(
          code: AppErrorCodes.notification,
          message: 'The first-login email could not be prepared.',
          error: error,
        );
      }

      await SessionManager.saveAccountId(account.id);
      TextInput.finishAutofillContext(shouldSave: true);
      if (!mounted) return;
      if (notificationWarning != null) {
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Signed in'),
            content: AppErrorMessage(
              'You are signed in, but the first-login email could not be sent.\n$notificationWarning',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK'),
              ),
            ],
          ),
        );
        if (!mounted) return;
      }
      appBackgroundController.showForAccountType(account.accountType);
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => NaviHandler(account: account)),
        (route) => false,
      );
    } catch (error) {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Unable to sign in'),
          content: AppErrorMessage(
            formatAppError(
              code: AppErrorCodes.loginSession,
              message: 'Could not save your sign-in session.',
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
    } finally {
      if (mounted) setState(() => _signingIn = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthPage(
      heading: 'Log in',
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
          controller: _passwordController,
          label: 'Password',
          hint: 'Enter your password here',
          obscureText: true,
          keyboardType: TextInputType.visiblePassword,
          autofillHints: const [AutofillHints.password],
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => _submitLogin(),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
              foregroundColor: Theme.of(context).colorScheme.onSurface,
              textStyle: const TextStyle(
                fontSize: 12,
                decoration: TextDecoration.underline,
              ),
            ),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const ForgotPassword()),
              );
            },
            child: const Text('Forgot password?'),
          ),
        ),
        const SizedBox(height: 8),
        AuthActionButton(
          onPressed: _signingIn ? null : _submitLogin,
          child: _signingIn
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Login'),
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
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const SignIn()),
            );
          },
          child: const Text('Don\'t have an account? Sign in'),
        ),
      ],
    );
  }
}
