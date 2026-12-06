import 'package:flutter/material.dart';

import '../../database/account.dart';
import '../../services/app_errors.dart';
import '../../services/rent_request_notification.dart';

class AccountsList extends StatefulWidget {
  final Account loggedInAccount;

  const AccountsList({super.key, required this.loggedInAccount});

  @override
  State<AccountsList> createState() => _AccountsListState();
}

class _AccountsListState extends State<AccountsList> {
  static const _accountTypes = ['client', 'driver', 'manager', 'admin'];
  late Future<List<Account>> _accounts;
  final Set<int> _updatingAccountIds = {};

  bool get _isAdmin => widget.loggedInAccount.accountType == 'admin';
  bool get _canViewAccounts =>
      _isAdmin || widget.loggedInAccount.accountType == 'manager';

  @override
  void initState() {
    super.initState();
    _accounts = _canViewAccounts
        ? Account.fetchAll()
        : Future<List<Account>>.value(const []);
  }

  void _reload() {
    setState(() {
      _accounts = _canViewAccounts
          ? Account.fetchAll()
          : Future<List<Account>>.value(const []);
    });
  }

  Future<void> _assignAccountType(Account account, String newType) async {
    if (!_isAdmin || account.accountType == newType) return;
    setState(() => _updatingAccountIds.add(account.id));
    try {
      final updated = await account.assignAccountType(
        newType,
        assignedBy: widget.loggedInAccount,
      );
      if (updated) {
        account.accountType = newType;
        try {
          await sendEmailNotification(
            recipient: account.email,
            subject: 'Your account role has changed',
            body: [
              'Hello ${account.firstName},',
              '',
              'Your Van Rental account role has been changed to "$newType".',
              'If you have questions, please contact an administrator.',
            ].join('\n'),
          );
          if (mounted) _showMessage('Account role updated; notification started.');
        } catch (error) {
          if (mounted) {
            _showMessage(
              formatAppError(
                code: AppErrorCodes.notification,
                message: 'Account role updated, but the notification email could not be sent.',
                error: error,
              ),
              isError: true,
            );
          }
        }
        if (mounted) {
          setState(() {
            if (account.id == widget.loggedInAccount.id) {
              widget.loggedInAccount.accountType = newType;
            }
          });
        }
      } else {
        if (mounted) {
          _showMessage(
            formatAppError(
              code: AppErrorCodes.accountRoleUpdate,
              message:
                  'Role was not changed. Confirm you still have admin access.',
            ),
          );
        }
      }
    } catch (error) {
      if (mounted) {
        _showMessage(
          formatAppError(
            code: AppErrorCodes.accountRoleUpdate,
            message: 'Unable to update the account role.',
            error: error,
          ),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _updatingAccountIds.remove(account.id));
      }
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: AppErrorMessage(message),
        backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
      ),
    );
  }

  Widget _accountCard(Account account) {
    final isUpdating = _updatingAccountIds.contains(account.id);
    final canChangeRole = _isAdmin && account.id != widget.loggedInAccount.id;
    return Card(
      child: ListTile(
        title: Text('${account.firstName} ${account.lastName}'.trim()),
        subtitle: Text(
          '${account.email}\n${account.contactNo} · ${account.address}\nAccount #${account.accountCode}',
        ),
        isThreeLine: true,
        trailing: isUpdating
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : canChangeRole
            ? DropdownButton<String>(
                value: account.accountType,
                isExpanded: false,
                items: _accountTypes
                    .map(
                      (type) =>
                          DropdownMenuItem(value: type, child: Text(type)),
                    )
                    .toList(),
                onChanged: (type) {
                  if (type != null) _assignAccountType(account, type);
                },
              )
            : Chip(label: Text(account.accountType)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_canViewAccounts) {
      return Scaffold(
        appBar: AppBar(title: const Text('Accounts')),
        body: const Center(
          child: Text('Only managers and admins can view this list.'),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Accounts'),
        actions: [
          IconButton(
            onPressed: _reload,
            tooltip: 'Refresh accounts',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<Account>>(
        future: _accounts,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppErrorMessage(
                    formatAppError(
                      code: AppErrorCodes.accountLoad,
                      message: 'Unable to load accounts.',
                      error: snapshot.error,
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: _reload, child: const Text('Retry')),
                ],
              ),
            );
          }

          final accounts = snapshot.data ?? const <Account>[];
          if (accounts.isEmpty) {
            return const Center(child: Text('No accounts were found.'));
          }
          return RefreshIndicator(
            onRefresh: () async {
              final refreshed = Account.fetchAll();
              setState(() {
                _accounts = refreshed;
              });
              await refreshed;
            },
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: accounts.length,
              itemBuilder: (context, index) => _accountCard(accounts[index]),
            ),
          );
        },
      ),
    );
  }
}
