import 'package:flutter/material.dart';

import '../database/account.dart';
import 'management/accounts_list.dart';
import 'management/destinations.dart';
import 'management/feedback.dart';
import 'management/rent_logs.dart';
import 'management/rent_requests.dart';
import 'management/unit_mgmt.dart';

class Manager extends StatefulWidget {
  final Account account;

  const Manager({super.key, required this.account});

  @override
  State<Manager> createState() => _ManagerState();
}

class _ManagerState extends State<Manager> {
  int _selectedIndex = 0;
  final _rentRequestsKey = GlobalKey<RentRequestsManagementState>();
  final _rentLogsKey = GlobalKey<RentLogsState>();
  final _feedbackKey = GlobalKey<FeedbackManagementState>();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final canManage =
        widget.account.accountType == 'manager' ||
        widget.account.accountType == 'admin';
    if (!canManage) {
      return Scaffold(
        body: const Center(
          child: Text('Only managers and admins can access management tools.'),
        ),
      );
    }

    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          const UnitManagement(),
          RentRequestsManagement(key: _rentRequestsKey),
          RentLogs(key: _rentLogsKey),
          FeedbackManagement(key: _feedbackKey, account: widget.account),
          const Destinations(),
          AccountsList(loggedInAccount: widget.account),
        ],
      ),
      bottomNavigationBar: NavigationBarTheme(
        data: NavigationBarThemeData(
          height: 68,
          indicatorColor: colorScheme.secondaryContainer,
          labelTextStyle: WidgetStateProperty.resolveWith(
            (states) => TextStyle(
              fontSize: 10,
              color: states.contains(WidgetState.selected)
                  ? colorScheme.onSecondaryContainer
                  : colorScheme.onSurfaceVariant,
            ),
          ),
          iconTheme: WidgetStateProperty.resolveWith(
            (states) => IconThemeData(
              size: 21,
              color: states.contains(WidgetState.selected)
                  ? colorScheme.onSecondaryContainer
                  : colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        child: NavigationBar(
          backgroundColor: colorScheme.surfaceContainerLow,
          elevation: 0,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          selectedIndex: _selectedIndex,
          onDestinationSelected: (index) {
            setState(() => _selectedIndex = index);
            if (index == 1) _rentRequestsKey.currentState?.reload();
            if (index == 2) _rentLogsKey.currentState?.reload();
            if (index == 3) _feedbackKey.currentState?.reload();
          },
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.directions_car_outlined),
              selectedIcon: Icon(Icons.directions_car),
              label: 'Units',
            ),
            NavigationDestination(
              icon: Icon(Icons.receipt_long_outlined),
              selectedIcon: Icon(Icons.receipt_long),
              label: 'Requests',
            ),
            NavigationDestination(
              icon: Icon(Icons.assignment_turned_in_outlined),
              selectedIcon: Icon(Icons.assignment_turned_in),
              label: 'Rents',
            ),
            NavigationDestination(
              icon: Icon(Icons.rate_review_outlined),
              selectedIcon: Icon(Icons.rate_review),
              label: 'Feedback',
            ),
            NavigationDestination(
              icon: Icon(Icons.location_on_outlined),
              selectedIcon: Icon(Icons.location_on),
              label: 'Destinations',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Accounts',
            ),
          ],
        ),
      ),
    );
  }
}
