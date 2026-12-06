import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:van_rental/database/account.dart';
import 'package:van_rental/database/database.dart';
import 'package:van_rental/database/rent_completed.dart';
import 'package:van_rental/screens/driver_mgmt/rent_drive.dart';

final _rent = RentCompletedDetails(
  id: 1,
  createdAt: DateTime(2026, 12, 4, 23, 54),
  requestCreatedAt: DateTime(2026, 12, 4, 20),
  requestId: 3,
  requestCode: 'REQ-DRIVER',
  unitId: 4,
  unitName: 'Family Van',
  unitCode: 'UNIT-12345',
  plateNumber: 'ABC-123',
  customerName: 'Casey Customer',
  customerContact: '12345678901',
  driverName: 'Alex Driver',
  driverAverageRating: null,
  driverRatingCount: 0,
  days: 2,
  passengerCount: 4,
  rate: 1250,
  destinationFrom: 'Town A',
  destinationTo: 'Town B',
  amountTendered: 2500,
  discount: 0,
  change: 0,
  unitStatus: 'Occupied',
  notes: 'Use the side entrance',
);

final _returnedRent = RentCompletedDetails(
  id: 2,
  requestId: 4,
  requestCode: 'REQ-RETURNED',
  unitId: 5,
  unitName: 'City Van',
  unitCode: 'UNIT-67890',
  plateNumber: 'XYZ-987',
  customerName: 'Morgan Renter',
  driverName: 'Alex Driver',
  driverAverageRating: null,
  driverRatingCount: 0,
  days: 1,
  passengerCount: 2,
  rate: 900,
  amountTendered: 900,
  discount: 0,
  change: 0,
  unitStatus: 'Returned',
  notes: 'Return inspection complete',
);

final _driver = Account(
  id: 7,
  email: 'driver@example.com',
  accountType: 'driver',
  firstName: 'Alex',
  lastName: 'Driver',
);

Future<void> _pumpDriverRents(
  WidgetTester tester,
  List<RentCompletedDetails> rents,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: RentDrive(
        account: _driver,
        loadRents: () async => rents,
        updateStatus: (rent, status) async {},
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('driver status updates reject denied rentals', () async {
    final completedRent = RentCompleted(
      id: _rent.id,
      requestId: _rent.requestId,
      amountTendered: _rent.amountTendered,
    );

    await expectLater(
      completedRent.updateAssignedDriverStatus(
        driverAccountId: _driver.id,
        status: 'Denied',
      ),
      throwsArgumentError,
    );
  });

  test('returned rentals reject further status changes', () async {
    final completedRent = RentCompleted(
      id: _returnedRent.id,
      requestId: _returnedRent.requestId,
      amountTendered: _returnedRent.amountTendered,
      unitStatus: 'Returned',
    );

    await expectLater(
      completedRent.updateAssignedDriverStatus(
        driverAccountId: _driver.id,
        status: 'On situation',
      ),
      throwsStateError,
    );
    await expectLater(
      completedRent.updateUnitStatus('Occupied'),
      throwsStateError,
    );
  });

  test('driver status update reports failed notification queueing', () async {
    DatabaseApi.testHandler = (method, uri, body) async => {
      'updated': true,
      'notificationQueued': false,
    };
    addTearDown(() => DatabaseApi.testHandler = null);

    final notificationQueued =
        await RentCompleted(
          id: _rent.id,
          requestId: _rent.requestId,
          amountTendered: _rent.amountTendered,
        ).updateAssignedDriverStatus(
          driverAccountId: _driver.id,
          status: 'On situation',
        );

    expect(notificationQueued, isFalse);
  });

  testWidgets('driver sees assigned rental details without denial controls', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: RentDrive(
          account: _driver,
          loadRents: () async => [_rent],
          updateStatus: (rent, status) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('REQ-DRIVER'), findsOneWidget);
    await tester.tap(find.text('REQ-DRIVER'));
    await tester.pumpAndSettle();

    expect(find.text('Customer and route'), findsOneWidget);
    expect(find.text('Casey Customer'), findsOneWidget);
    expect(find.text('Town A to Town B'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Use the side entrance'),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Use the side entrance'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('driver-detail-rent-status')),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    expect(
      find.byKey(const ValueKey('driver-detail-rent-status')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('driver-detail-rent-status')));
    await tester.pumpAndSettle();
    expect(find.text('Denied'), findsNothing);
    expect(find.text('Returned'), findsOneWidget);
  });

  testWidgets('returned rentals have locked condition controls', (
    tester,
  ) async {
    await _pumpDriverRents(tester, [_returnedRent]);

    final dropdown = tester.widget<DropdownButton<String>>(
      find.byKey(ValueKey('driver-rent-status-${_returnedRent.id}')),
    );
    expect(dropdown.onChanged, isNull);
    expect(dropdown.items!.map((item) => item.value), ['Returned']);
  });

  testWidgets('driver can update an assigned rent status from details', (
    tester,
  ) async {
    String? updatedStatus;
    await tester.pumpWidget(
      MaterialApp(
        home: RentDrive(
          account: _driver,
          loadRents: () async => [_rent],
          updateStatus: (rent, status) async {
            updatedStatus = status;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('REQ-DRIVER'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('driver-detail-rent-status')),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.byKey(const ValueKey('driver-detail-rent-status')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Returned').last);
    await tester.pumpAndSettle();

    expect(find.text('Confirm unit return'), findsOneWidget);
    expect(updatedStatus, isNull);
    await tester.tap(find.text('Confirm return'));
    await tester.pumpAndSettle();

    expect(updatedStatus, 'Returned');
    expect(find.text('Driver Management'), findsOneWidget);
  });

  testWidgets('driver can cancel a return confirmation', (tester) async {
    String? updatedStatus;
    await tester.pumpWidget(
      MaterialApp(
        home: RentDrive(
          account: _driver,
          loadRents: () async => [_rent],
          updateStatus: (rent, status) async {
            updatedStatus = status;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(ValueKey('driver-rent-status-${_rent.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Returned').last);
    await tester.pumpAndSettle();

    expect(find.text('Confirm unit return'), findsOneWidget);
    expect(updatedStatus, isNull);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(updatedStatus, isNull);
  });

  testWidgets('driver rent search matches notes and route', (tester) async {
    await _pumpDriverRents(tester, [_rent, _returnedRent]);

    await tester.enterText(
      find.byKey(const ValueKey('driver-rent-search')),
      'side entrance',
    );
    await tester.pumpAndSettle();

    expect(find.text('REQ-DRIVER'), findsOneWidget);
    expect(
      find.text('No assigned rents match your search and status filter.'),
      findsNothing,
    );

    await tester.enterText(
      find.byKey(const ValueKey('driver-rent-search')),
      'Town B',
    );
    await tester.pumpAndSettle();
    expect(find.text('REQ-DRIVER'), findsOneWidget);
  });

  testWidgets('driver status filter excludes denied and filters conditions', (
    tester,
  ) async {
    await _pumpDriverRents(tester, [_rent, _returnedRent]);

    await tester.tap(find.byKey(const ValueKey('driver-rent-status-filter')));
    await tester.pumpAndSettle();
    expect(find.text('Denied'), findsNothing);
    await tester.tap(find.text('Returned').last);
    await tester.pumpAndSettle();

    expect(find.text('REQ-RETURNED'), findsOneWidget);
    expect(find.text('REQ-DRIVER'), findsNothing);
  });
}
