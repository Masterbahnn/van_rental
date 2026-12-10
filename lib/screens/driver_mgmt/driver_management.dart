import 'package:flutter/material.dart';

import '../../database/account.dart';
import 'rent_confirmation.dart';
import 'rent_drive.dart';

class DriverManagement extends StatefulWidget {
  final Account account;

  const DriverManagement({super.key, required this.account});

  @override
  State<DriverManagement> createState() => _DriverManagementState();
}

class _DriverManagementState extends State<DriverManagement> {
  int _selectedIndex = 0;
  final _trackerKey = GlobalKey<RentDriveState>();
  final _confirmationKey = GlobalKey<RentConfirmationState>();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          RentDrive(key: _trackerKey, account: widget.account),
          RentConfirmation(key: _confirmationKey, account: widget.account),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
          if (index == 0) _trackerKey.currentState?.reload();
          if (index == 1) _confirmationKey.currentState?.reload();
        },
        indicatorColor: colorScheme.secondaryContainer,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.location_searching_outlined),
            selectedIcon: Icon(Icons.location_searching),
            label: 'Driver Tracker',
          ),
          NavigationDestination(
            icon: Icon(Icons.fact_check_outlined),
            selectedIcon: Icon(Icons.fact_check),
            label: 'Confirmations',
          ),
        ],
      ),
    );
  }
}
