import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:van_rental/database/account.dart';
import 'package:van_rental/database/rent_request.dart';
import 'package:van_rental/screens/management/rent_requests.dart';

const _request = RentRequestDetails(
  id: 5,
  code: 'REQ-12345',
  driverAccountId: 7,
  driverName: 'Taylor Driver',
  passengerCount: 3,
  days: 2,
  rate: 125.5,
  customerName: 'Alex Renter',
  customerEmail: 'alex@example.com',
  customerContact: '1234567890',
  unitName: 'Van A',
  unitCode: 'UNIT-12345',
  plateNumber: 'ABC-123',
  destinationFrom: 'Town A',
  destinationTo: 'Town B',
  kilometers: 42,
);

void main() {
  Future<void> openRequestDetails(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: RentRequestsManagement(
          loadRequests: () async => [_request],
          loadDrivers: () async => [
            Account(
              id: 7,
              email: 'taylor@example.com',
              accountType: 'driver',
              firstName: 'Taylor',
              lastName: 'Driver',
            ),
            Account(
              id: 8,
              email: 'jordan@example.com',
              accountType: 'driver',
              firstName: 'Jordan',
              lastName: 'Driver',
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('REQ-12345'));
    await tester.pumpAndSettle();
    expect(find.text('Request details'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, -1000));
    await tester.pumpAndSettle();
  }

  testWidgets('denial submission closes without a disposed controller', (
    tester,
  ) async {
    await openRequestDetails(tester);

    await tester.tap(find.text('Deny'));
    await tester.pumpAndSettle();
    expect(find.text('Notes (optional)'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Dates unavailable');
    await tester.tap(find.text('Deny request'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('approval submission closes without a disposed controller', (
    tester,
  ) async {
    await openRequestDetails(tester);

    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    expect(find.text('Notes (optional)'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, 'Bring documentation');
    await tester.tap(find.text('Approve').last);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('approval dialog allows choosing a replacement driver', (
    tester,
  ) async {
    await openRequestDetails(tester);

    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    expect(find.text('Assigned driver'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('approval-driver-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jordan Driver · jordan@example.com'));
    await tester.pumpAndSettle();

    expect(find.text('Jordan Driver · jordan@example.com'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
