import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:van_rental/database/account.dart';
import 'package:van_rental/database/database.dart';
import 'package:van_rental/navigator.dart';
import 'package:van_rental/screens/management/accounts_list.dart';
import 'package:van_rental/screens/management/feedback.dart';
import 'package:van_rental/screens/manager.dart';

void main() {
  test('non-admin account cannot assign account types', () async {
    final target = Account(id: 2, email: 'person@example.com');
    final manager = Account(
      id: 1,
      email: 'manager@example.com',
      accountType: 'manager',
    );

    expect(
      await target.assignAccountType('admin', assignedBy: manager),
      isFalse,
    );
  });

  test('admin cannot change their own account role', () async {
    final adminAccount = Account(
      id: 1,
      email: 'admin@example.com',
      accountType: 'admin',
    );
    final admin = Account(
      id: 1,
      email: 'admin@example.com',
      accountType: 'admin',
    );

    for (final role in ['client', 'driver', 'manager', 'admin']) {
      expect(
        await adminAccount.assignAccountType(role, assignedBy: admin),
        isFalse,
      );
    }
  });

  testWidgets('account list blocks users without management roles', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AccountsList(
          loggedInAccount: Account(
            id: 1,
            email: 'client@example.com',
            accountType: 'client',
          ),
        ),
      ),
    );

    expect(
      find.text('Only managers and admins can view this list.'),
      findsOneWidget,
    );
  });

  testWidgets('management is only available from settings for managers', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: NaviHandler(
          account: Account(
            id: 1,
            email: 'manager@example.com',
            accountType: 'manager',
          ),
        ),
      ),
    );

    expect(find.text('Management Dashboard'), findsNothing);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Management Dashboard'), findsOneWidget);
  });

  testWidgets(
    'management tabs switch between units, destinations, and accounts',
    (tester) async {
      DatabaseApi.testHandler = (method, _, _) async {
        if (method == 'GET') return <dynamic>[];
        throw StateError('Unexpected API request in this widget test.');
      };
      addTearDown(() => DatabaseApi.testHandler = null);

      await tester.pumpWidget(
        MaterialApp(
          home: Manager(
            account: Account(
              id: 1,
              email: 'manager@example.com',
              accountType: 'manager',
            ),
          ),
        ),
      );

      expect(find.text('Unit Management'), findsOneWidget);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.byType(SafeArea),
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Requests').last);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Rental Requests'), findsOneWidget);

      await tester.tap(find.text('Rents').last);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Completed Rents'), findsOneWidget);

      await tester.tap(find.text('Feedback').last);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Experience'), findsOneWidget);
      expect(find.text('Drivers'), findsOneWidget);

      await tester.tap(find.text('Destinations').last);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Destinations'), findsNWidgets(2));

      await tester.tap(find.text('Accounts').last);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Accounts'), findsNWidgets(2));
    },
  );

  testWidgets('experience feedback offers database-supported types', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: FeedbackForm(
          account: Account(id: 1, email: 'manager@example.com'),
          driverFeedback: false,
        ),
      ),
    );

    await tester.tap(find.text('experience').first);
    await tester.pumpAndSettle();

    for (final type in [
      'experience',
      'van unit',
      'transaction',
      'visit',
      'development',
    ]) {
      expect(find.text(type), findsWidgets);
    }
  });

  testWidgets('management is not available in settings for clients', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: NaviHandler(account: Account(id: 1, email: 'client@example.com')),
      ),
    );

    await tester.tap(find.byTooltip('Settings'));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Management Dashboard'), findsNothing);
    expect(find.byTooltip('My Requests'), findsOneWidget);
  });
}
