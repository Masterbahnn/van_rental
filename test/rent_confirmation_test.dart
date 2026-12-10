import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:van_rental/database/account.dart';
import 'package:van_rental/database/rent_completed.dart';
import 'package:van_rental/screens/driver_mgmt/rent_confirmation.dart';

void main() {
  testWidgets('assigned driver can review and accept a rent confirmation', (
    tester,
  ) async {
    final rent = RentCompletedDetails(
      id: 1,
      createdAt: DateTime(2026, 12, 4),
      requestId: 4,
      requestCode: 'REQ-CONFIRM',
      unitId: 3,
      unitName: 'Family Van',
      unitCode: 'UNIT-12345',
      plateNumber: 'ABC-123',
      customerName: 'Casey Customer',
      customerContact: '1234567890',
      driverName: 'Alex Driver',
      driverAverageRating: null,
      driverRatingCount: 0,
      days: 2,
      passengerCount: 3,
      rate: 100,
      destinationFrom: 'Town A',
      destinationTo: 'Town B',
      amountTendered: 200,
      discount: 0,
      change: 0,
      unitStatus: 'Waiting Driver Confirmation',
    );
    bool? accepted;

    await tester.pumpWidget(
      MaterialApp(
        home: RentConfirmation(
          account: Account(
            id: 7,
            email: 'alex@example.com',
            accountType: 'driver',
          ),
          loadConfirmations: () async => [rent],
          decideConfirmation: (rent, decision) async {
            accepted = decision;
            return true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('REQ-CONFIRM'), findsOneWidget);
    await tester.tap(find.text('REQ-CONFIRM'));
    await tester.pumpAndSettle();
    expect(find.text('Confirm rental'), findsOneWidget);
    expect(find.text('Requester and route'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Approve'),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    expect(find.text('Accept this rental?'), findsOneWidget);
    await tester.tap(find.text('Accept rental'));
    await tester.pumpAndSettle();

    expect(accepted, isTrue);
    expect(find.text('Confirmation List'), findsOneWidget);
  });
}
