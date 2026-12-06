import 'package:flutter/material.dart';

import '../database/account.dart';
import '../database/database.dart';
import '../login.dart';
import '../services/app_errors.dart';
import '../services/app_background_controller.dart';
import '../services/app_theme_controller.dart';
import '../services/session_manager.dart';
import 'settings/about.dart';
import 'settings/change_password.dart';
import 'settings/edit_account.dart';
import 'manager.dart';
import 'driver_mgmt/rent_drive.dart';

class SettingScreen extends StatefulWidget {
  final Account account;

  const SettingScreen({super.key, required this.account});

  @override
  State<SettingScreen> createState() => _SettingScreenState();
}

class _SettingScreenState extends State<SettingScreen> {
  bool _savingTheme = false;

  Future<void> _setDarkMode(bool enabled) async {
    setState(() => _savingTheme = true);
    try {
      await appThemeController.setDarkMode(enabled);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: AppErrorMessage(
              formatAppError(
                code: AppErrorCodes.themePreference,
                message: 'Unable to save the theme preference.',
                error: error,
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _savingTheme = false);
    }
  }

  Future<void> _editAccount() async {
    final updated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => EditAccountScreen(account: widget.account),
      ),
    );
    if (updated == true && mounted) {
      setState(() {});
    }
  }

  Future<void> _signOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You will need to Log in again to continue.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await SessionManager.clearAccessToken();
      await SessionManager.clear();
      DatabaseApi.setAccessToken(null);
      if (!mounted) return;
      appBackgroundController.showAuthentication();
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => const Login()),
        (route) => false,
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: AppErrorMessage(
            formatAppError(
              code: AppErrorCodes.signOut,
              message: 'Unable to sign out.',
              error: error,
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 24),
        children: [
          Text(
            'Settings',
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              color: colorScheme.onSurface,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 16),
          Card(
            color: colorScheme.surfaceContainerHighest,
            elevation: 2,
            margin: const EdgeInsets.only(bottom: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            child: AnimatedBuilder(
              animation: appThemeController,
              builder: (context, _) => SwitchListTile(
                secondary: Icon(
                  Icons.dark_mode_outlined,
                  color: colorScheme.onSurface,
                ),
                title: const Text(
                  'Dark mode',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text('Apply a darker theme across the app'),
                value: appThemeController.isDarkMode,
                onChanged: _savingTheme ? null : _setDarkMode,
              ),
            ),
          ),
          _SettingsCard(
            icon: Icons.info_outline,
            title: 'About',
            subtitle: 'Learn about Van Rental',
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute(builder: (context) => const AboutScreen()),
            ),
          ),
          _SettingsCard(
            icon: Icons.person_outline,
            title: 'Edit Account',
            subtitle: '${widget.account.firstName} ${widget.account.lastName}'
                .trim(),
            onTap: _editAccount,
          ),
          _SettingsCard(
            icon: Icons.lock_outline,
            title: 'Change Password',
            onTap: () {
              Navigator.push<void>(
                context,
                MaterialPageRoute(
                  builder: (context) =>
                      ChangePasswordScreen(account: widget.account),
                ),
              );
            },
          ),
          if (widget.account.accountType == 'manager' ||
              widget.account.accountType == 'admin')
            _SettingsCard(
              icon: Icons.admin_panel_settings_outlined,
              title: 'Management Dashboard',
              onTap: () => Navigator.push<void>(
                context,
                MaterialPageRoute(
                  builder: (context) => Manager(account: widget.account),
                ),
              ),
            ),
          if (widget.account.accountType == 'driver')
            _SettingsCard(
              icon: Icons.local_shipping_outlined,
              title: 'Driver Management',
              subtitle: 'View assigned rents and update their status',
              onTap: () => Navigator.push<void>(
                context,
                MaterialPageRoute(
                  builder: (context) => RentDrive(account: widget.account),
                ),
              ),
            ),
          const SizedBox(height: 24),
          SizedBox(
            height: 52,
            child: FilledButton.icon(
              onPressed: _signOut,
              label: const Align(
                alignment: Alignment.center,
                child: Text(
                  'Log out',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16),
                ),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: colorScheme.errorContainer,
                foregroundColor: colorScheme.onErrorContainer,
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  const _SettingsCard({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      color: colorScheme.surfaceContainerHighest,
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: ListTile(
        leading: Icon(icon, color: colorScheme.onSurface),
        title: Text(
          title,
          style: TextStyle(
            color: colorScheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: subtitle == null || subtitle!.isEmpty
            ? null
            : Text(subtitle!),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
