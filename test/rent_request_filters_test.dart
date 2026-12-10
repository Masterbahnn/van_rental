import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:van_rental/database/rent_request.dart';
import 'package:van_rental/screens/management/rent_requests.dart';

final _requests = [
  RentRequestDetails(
    id: 1,
    code: 'REQ-PENDING',
    createdAt: DateTime(2026, 12, 4, 10),
    passengerCount: 2,
    days: 1,
    rate: 100,
    customerName: 'Alex Renter',
    unitName: 'Van A',
    unitCode: 'UNIT-A',
    plateNumber: 'AAA-111',
    destinationFrom: 'Town A',
    destinationTo: 'Town B',
    kilometers: 10,
    status: 'Pending',
  ),
  RentRequestDetails(
    id: 2,
    code: 'REQ-DENIED',
    passengerCount: 2,
    days: 1,
    rate: 100,
    customerName: 'Sam Renter',
    unitName: 'Van B',
    unitCode: 'UNIT-B',
    plateNumber: 'BBB-222',
    destinationFrom: 'Town A',
    destinationTo: 'Town Z',
    kilometers: 20,
    status: 'Denied',
  ),
  RentRequestDetails(
    id: 3,
    code: 'REQ-OCCUPIED',
    passengerCount: 3,
    days: 2,
    rate: 125,
    customerName: 'Taylor Renter',
    unitName: 'Van C',
    unitCode: 'UNIT-C',
    plateNumber: 'CCC-333',
    destinationFrom: 'Town B',
    destinationTo: 'Town C',
    kilometers: 30,
    status: 'Occupied',
  ),
  RentRequestDetails(
    id: 4,
    code: 'REQ-RETURNED',
    passengerCount: 1,
    days: 1,
    rate: 90,
    customerName: 'Jordan Renter',
    unitName: 'Van D',
    unitCode: 'UNIT-D',
    plateNumber: 'DDD-444',
    destinationFrom: 'Town C',
    destinationTo: 'Town D',
    kilometers: 40,
    status: 'Returned',
  ),
  RentRequestDetails(
    id: 5,
    code: 'REQ-MAINTENANCE',
    passengerCount: 1,
    days: 1,
    rate: 90,
    customerName: 'Casey Renter',
    unitName: 'Van E',
    unitCode: 'UNIT-E',
    plateNumber: 'EEE-555',
    destinationFrom: 'Town D',
    destinationTo: 'Town E',
    kilometers: 50,
    status: 'On situation',
  ),
];

Future<void> _pumpRequests(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      home: RentRequestsManagement(loadRequests: () async => _requests),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('management request list shows the request date', (tester) async {
    await _pumpRequests(tester);

    expect(find.textContaining('Requested:'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('rental-request-date-sort')),
      findsOneWidget,
    );
  });

  testWidgets('rental request search matches route text', (tester) async {
    await _pumpRequests(tester);

    await tester.enterText(
      find.byKey(const ValueKey('rental-request-search')),
      'town z',
    );
    await tester.pumpAndSettle();

    expect(find.text('REQ-DENIED'), findsOneWidget);
    expect(find.text('REQ-PENDING'), findsNothing);
    expect(find.text('REQ-OCCUPIED'), findsNothing);
    expect(find.text('REQ-RETURNED'), findsNothing);
  });

  testWidgets('approved filter includes active and returned completed rents', (
    tester,
  ) async {
    await _pumpRequests(tester);

    await tester.tap(
      find.byKey(const ValueKey('rental-request-status-filter')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Approved').last);
    await tester.pumpAndSettle();

    expect(find.text('REQ-OCCUPIED'), findsOneWidget);
    expect(find.text('REQ-RETURNED'), findsOneWidget);
    expect(find.text('REQ-MAINTENANCE'), findsOneWidget);
    expect(find.text('REQ-PENDING'), findsNothing);
    expect(find.text('REQ-DENIED'), findsNothing);
  });
}
