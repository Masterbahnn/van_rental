import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:van_rental/database/account.dart';
import 'package:van_rental/database/database.dart';
import 'package:van_rental/screens/driver_mgmt/driver_management.dart';

void main() {
  testWidgets('driver management navigates between tracker and confirmations', (
    tester,
  ) async {
    DatabaseApi.testHandler = (method, uri, body) async => [];
    addTearDown(() => DatabaseApi.testHandler = null);

    await tester.pumpWidget(
      MaterialApp(
        home: DriverManagement(
          account: Account(
            id: 7,
            email: 'alex@example.com',
            accountType: 'driver',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Driver Management'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.fact_check_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Confirmation List'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.location_searching_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Driver Management'), findsOneWidget);
  });
}
