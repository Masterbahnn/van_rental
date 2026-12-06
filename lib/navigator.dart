import 'package:flutter/material.dart';

import 'database/account.dart';
import 'screens/home.dart';
import 'screens/units.dart';
import 'screens/settings.dart';
import 'screens/rent_requests.dart';

class NaviHandler extends StatefulWidget {
  final Account account;

  const NaviHandler({super.key, required this.account});

  @override
  State<NaviHandler> createState() => _NaviHandlerState();
}

class _NaviHandlerState extends State<NaviHandler> {
  int _selectedIndex = 0;
  final _unitsKey = GlobalKey<UnitScreenState>();
  final _rentRequestsKey = GlobalKey<RentRequestsState>();

  void _selectTab(int index) {
    setState(() => _selectedIndex = index);
    if (index == 1) _unitsKey.currentState?.reload();
    if (index == 2) _rentRequestsKey.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final pages = <Widget>[
      HomeScreen(account: widget.account, onSelectTab: _selectTab),
      UnitScreen(key: _unitsKey, account: widget.account),
      RentRequests(key: _rentRequestsKey, account: widget.account),
      SettingScreen(account: widget.account),
    ];
    const destinations = <({IconData icon, String label})>[
      (icon: Icons.home_outlined, label: 'Home'),
      (icon: Icons.directions_car_outlined, label: 'Units'),
      (icon: Icons.description_outlined, label: 'My Requests'),
      (icon: Icons.settings_outlined, label: 'Settings'),
    ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        toolbarHeight: 60,
        title: Row(
          children: [
            Image.asset('lib/assets/icon.png', width: 42, height: 42),
            const SizedBox(width: 10),
            const Text(
              'Van Transport Rental System',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
      body: IndexedStack(index: _selectedIndex, children: pages),
      bottomNavigationBar: SafeArea(
        child: Container(
          margin: const EdgeInsets.fromLTRB(22, 8, 22, 0),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: colorScheme.shadow.withValues(alpha: 0.18),
                blurRadius: 5,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (var index = 0; index < destinations.length; index++)
                IconButton(
                  tooltip: destinations[index].label,
                  onPressed: () => _selectTab(index),
                  style: IconButton.styleFrom(
                    backgroundColor: _selectedIndex == index
                        ? colorScheme.primary
                        : colorScheme.surfaceContainerHighest,
                    foregroundColor: _selectedIndex == index
                        ? colorScheme.onPrimary
                        : colorScheme.onSurfaceVariant,
                    fixedSize: const Size(48, 48),
                    shape: const CircleBorder(),
                  ),
                  icon: Icon(destinations[index].icon, size: 25),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
