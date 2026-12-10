import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:van_rental/database/rent_completed.dart';
import 'package:van_rental/screens/management/rent_logs.dart';

final _rents = [
  RentCompletedDetails(
    id: 1,
    createdAt: DateTime(2026, 12, 4, 23, 54),
    requestCreatedAt: DateTime(2026, 12, 3, 10),
    requestId: 1,
    requestCode: 'REQ-DENIED',
    unitId: 1,
    unitName: 'Van A',
    unitCode: 'UNIT-A',
    plateNumber: 'AAA-111',
    customerName: 'Alex Renter',
    driverName: 'Driver A',
    driverAverageRating: null,
    driverRatingCount: 0,
    days: 1,
    rate: 100,
    amountTendered: 0,
    discount: 0,
    change: 0,
    unitStatus: 'Denied',
  ),
  RentCompletedDetails(
    id: 2,
    requestId: 2,
    requestCode: 'REQ-OCCUPIED',
    unitId: 2,
    unitName: 'Van B',
    unitCode: 'UNIT-B',
    plateNumber: 'BBB-222',
    customerName: 'Sam Renter',
    driverName: 'Driver B',
    driverAverageRating: null,
    driverRatingCount: 0,
    days: 2,
    rate: 125,
    amountTendered: 250,
    discount: 0,
    change: 0,
    unitStatus: 'Occupied',
  ),
  RentCompletedDetails(
    id: 3,
    requestId: 3,
    requestCode: 'REQ-RETURNED',
    unitId: 3,
    unitName: 'Van C',
    unitCode: 'UNIT-C',
    plateNumber: 'CCC-333',
    customerName: 'Taylor Renter',
    driverName: 'Driver C',
    driverAverageRating: null,
    driverRatingCount: 0,
    days: 1,
    rate: 90,
    amountTendered: 90,
    discount: 0,
    change: 0,
    unitStatus: 'Returned',
    notes: 'Special pickup memo',
  ),
  RentCompletedDetails(
    id: 4,
    requestId: 4,
    requestCode: 'REQ-MAINTENANCE',
    unitId: 4,
    unitName: 'Van D',
    unitCode: 'UNIT-D',
    plateNumber: 'DDD-444',
    customerName: 'Jordan Renter',
    driverName: 'Driver D',
    driverAverageRating: null,
    driverRatingCount: 0,
    days: 1,
    rate: 90,
    amountTendered: 90,
    discount: 0,
    change: 0,
    unitStatus: 'On situation',
  ),
];

Future<void> _pumpRentLogs(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(home: RentLogs(loadRents: () async => _rents)),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('completed rent details display the record timestamp', (
    tester,
  ) async {
    await _pumpRentLogs(tester);

    expect(find.textContaining('11:54 PM'), findsOneWidget);
    expect(find.textContaining('Requested:'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('completed-rent-date-sort')),
      findsOneWidget,
    );
  });

  testWidgets('hides record date when it is unavailable', (tester) async {
    await _pumpRentLogs(tester);

    expect(find.text('Rent recorded: Unavailable'), findsNothing);
    expect(find.textContaining('Rent recorded:'), findsOneWidget);
  });

  testWidgets('completed rent search matches saved notes', (tester) async {
    await _pumpRentLogs(tester);

    await tester.enterText(
      find.byKey(const ValueKey('completed-rent-search')),
      'pickup memo',
    );
    await tester.pumpAndSettle();

    expect(find.text('REQ-RETURNED'), findsOneWidget);
    expect(find.text('REQ-DENIED'), findsNothing);
  });

  testWidgets('approved filter includes non-denied completed statuses', (
    tester,
  ) async {
    await _pumpRentLogs(tester);

    await tester.tap(
      find.byKey(const ValueKey('completed-rent-status-filter')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Approved').last);
    await tester.pumpAndSettle();

    expect(find.text('REQ-OCCUPIED'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('REQ-RETURNED'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('REQ-RETURNED'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('REQ-MAINTENANCE'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('REQ-MAINTENANCE'), findsOneWidget);
    expect(find.text('REQ-DENIED'), findsNothing);
  });
}
