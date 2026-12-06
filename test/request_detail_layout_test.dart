import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:van_rental/database/rent_request.dart';
import 'package:van_rental/screens/management/rent_requests.dart';
import 'package:van_rental/screens/rent_request.dart';

void main() {
  testWidgets('management request details are grouped into styled cards', (
    tester,
  ) async {
    final request = RentRequestDetails(
      id: 1,
      code: 'REQ-12345',
      createdAt: DateTime(2026, 12, 4, 23, 54),
      passengerCount: 4,
      days: 2,
      rate: 1250,
      unitId: 5,
      customerName: 'Casey Customer',
      customerEmail: 'casey@example.com',
      customerContact: '12345678901',
      driverAccountId: 7,
      driverName: 'Alex Driver',
      driverAverageRating: 4.5,
      driverRatingCount: 3,
      unitName: 'Family Van',
      unitCode: 'UNIT-12345',
      plateNumber: 'ABC-123',
      destinationFrom: 'Town A',
      destinationTo: 'Town B',
      kilometers: 42,
      status: 'Pending',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: RentRequestsManagement(loadRequests: () async => [request]),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('REQ-12345'));
    await tester.pumpAndSettle();

    expect(find.text('Customer details'), findsOneWidget);
    expect(find.text('Casey Customer'), findsOneWidget);
    expect(find.text('casey@example.com'), findsOneWidget);
    expect(find.text('Request created'), findsOneWidget);
    expect(find.textContaining('2026'), findsOneWidget);
    expect(find.byType(Card), findsWidgets);

    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.text('Rental details'), findsOneWidget);
    expect(find.text('Charges'), findsOneWidget);
    expect(find.text('Alex Driver'), findsOneWidget);
    expect(find.text('Approve'), findsOneWidget);
    expect(find.text('Total'), findsOneWidget);
    expect(find.text('2500.00'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('customer request details display the request timestamp', (
    tester,
  ) async {
    final request = RentRequestDetails(
      id: 1,
      code: 'REQ-12345',
      createdAt: DateTime(2026, 12, 4, 23, 54),
      passengerCount: 4,
      days: 2,
      rate: 1250,
      unitName: 'Family Van',
      unitCode: 'UNIT-12345',
      plateNumber: 'ABC-123',
      destinationFrom: 'Town A',
      destinationTo: 'Town B',
      kilometers: 42,
    );

    await tester.pumpWidget(
      MaterialApp(home: RentRequestDetailScreen(request: request)),
    );

    expect(find.text('Request created'), findsOneWidget);
    expect(find.textContaining('2026'), findsOneWidget);
  });
}
