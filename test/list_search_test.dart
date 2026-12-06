import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:van_rental/database/account.dart';
import 'package:van_rental/database/rent_request.dart';
import 'package:van_rental/database/unit.dart';
import 'package:van_rental/screens/management/unit_mgmt.dart';
import 'package:van_rental/screens/rent_requests.dart';
import 'package:van_rental/screens/units.dart';

final _units = [
  Unit(
    id: 1,
    code: 'UNIT-001',
    name: 'Foton Transvan',
    plateNumber: 'STR-023',
    passengerMax: 15,
    price: 15000,
    pictureRef: '',
    status: 'active',
  ),
  Unit(
    id: 2,
    code: 'UNIT-002',
    name: 'Hiace Grandia',
    plateNumber: 'DAS-3455',
    passengerMax: 19,
    price: 17000,
    pictureRef: '',
    status: 'under maintenance',
  ),
];

const _requests = [
  RentRequestDetails(
    id: 1,
    code: 'REQ-001',
    passengerCount: 3,
    days: 2,
    rate: 100,
    unitName: 'Foton Transvan',
    unitCode: 'UNIT-001',
    plateNumber: 'STR-023',
    destinationFrom: 'Lucena',
    destinationTo: 'Lopez',
    kilometers: 80,
    status: 'Pending',
  ),
  RentRequestDetails(
    id: 2,
    code: 'REQ-002',
    passengerCount: 4,
    days: 1,
    rate: 125,
    unitName: 'Hiace Grandia',
    unitCode: 'UNIT-002',
    plateNumber: 'DAS-3455',
    destinationFrom: 'Lucena',
    destinationTo: 'Pagbilao',
    kilometers: 30,
    status: 'Denied',
  ),
];

void main() {
  testWidgets('available units can be searched by plate number', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: UnitScreen(
          account: Account(id: 1, email: 'person@example.com'),
          loadUnits: () async => _units,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('available-unit-search')),
      'das-3455',
    );
    await tester.pumpAndSettle();

    expect(find.text('Hiace Grandia'), findsOneWidget);
    expect(find.text('Foton Transvan'), findsNothing);
  });

  testWidgets('my requests can be searched by destination', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: RentRequests(
          account: Account(id: 1, email: 'person@example.com'),
          loadRequests: () async => _requests,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('my-request-search')),
      'pagbilao',
    );
    await tester.pumpAndSettle();

    expect(find.text('REQ-002'), findsOneWidget);
    expect(find.text('REQ-001'), findsNothing);
  });

  testWidgets('unit management can be searched by status', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: UnitManagement(loadUnits: () async => _units)),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('unit-management-search')),
      'maintenance',
    );
    await tester.pumpAndSettle();

    expect(find.text('Hiace Grandia'), findsOneWidget);
    expect(find.text('Foton Transvan'), findsNothing);
  });
}
