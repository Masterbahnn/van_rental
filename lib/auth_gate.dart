import 'package:flutter/material.dart';

import 'database/account.dart';
import 'database/database.dart';
import 'login.dart';
import 'navigator.dart';
import 'services/app_background_controller.dart';
import 'services/app_errors.dart';
import 'services/session_manager.dart';

class AuthGate extends StatefulWidget {
  final Object? themeLoadError;

  const AuthGate({super.key, this.themeLoadError});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late Future<Account?> _account;
  bool _themeErrorShown = false;

  @override
  void initState() {
    super.initState();
    _account = _restoreAccount();
  }

  Future<Account?> _restoreAccount() async {
    final accountId = await SessionManager.loadAccountId();
    if (accountId == null) {
      appBackgroundController.showAuthentication();
      return null;
    }

    final token = await SessionManager.loadAccessToken();
    if (token == null || token.isEmpty) {
      await SessionManager.clear();
      appBackgroundController.showAuthentication();
      return null;
    }
    DatabaseApi.setAccessToken(token);

    Account? account;
    try {
      account = await Account.fetchById(accountId);
    } on ApiException catch (error) {
      if (error.statusCode != 401 && error.statusCode != 404) rethrow;
      await SessionManager.clear();
      await SessionManager.clearAccessToken();
      DatabaseApi.setAccessToken(null);
      appBackgroundController.showAuthentication();
      return null;
    }
    if (account == null) {
      await SessionManager.clear();
      await SessionManager.clearAccessToken();
      DatabaseApi.setAccessToken(null);
      appBackgroundController.showAuthentication();
    } else {
      appBackgroundController.showForAccountType(account.accountType);
    }
    return account;
  }

  void _retry() {
    setState(() {
      _account = _restoreAccount();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Account?>(
      future: _account,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (widget.themeLoadError != null && !_themeErrorShown) {
          _themeErrorShown = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: AppErrorMessage(
                  formatAppError(
                    code: AppErrorCodes.themeLoad,
                    message: 'Could not load the saved theme preference. The app started with its default theme.',
                    error: widget.themeLoadError,
                  ),
                ),
              ),
            );
          });
        }
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppErrorMessage(
                      formatAppError(
                        code: AppErrorCodes.sessionRestore,
                        message: 'Unable to restore your saved session.',
                        error: snapshot.error,
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(onPressed: _retry, child: const Text('Retry')),
                  ],
                ),
              ),
            ),
          );
        }

        final account = snapshot.data;
        if (account == null) return const Login();
        return NaviHandler(account: account);
      },
    );
  }
}
