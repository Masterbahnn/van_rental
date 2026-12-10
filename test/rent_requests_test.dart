import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:van_rental/database/account.dart';
import 'package:van_rental/database/database.dart';
import 'package:van_rental/database/destination.dart';
import 'package:van_rental/database/driver_rating.dart';
import 'package:van_rental/database/rent_request.dart';
import 'package:van_rental/database/unit.dart';
import 'package:van_rental/screens/rent_request.dart';
import 'package:van_rental/screens/rent_requests.dart';
import 'package:van_rental/screens/unit_info/util.dart';

void main() {
  testWidgets('my request list shows the request date', (tester) async {
    final request = RentRequestDetails(
      id: 8,
      code: 'REQ-DATE',
      createdAt: DateTime(2026, 12, 4, 10),
      passengerCount: 2,
      days: 1,
      rate: 100,
      unitName: 'Van',
      unitCode: 'UNIT-12345',
      plateNumber: 'ABC-123',
      destinationFrom: 'Town A',
      destinationTo: 'Town B',
      kilometers: 10,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: RentRequests(
          account: Account(id: 1, email: 'renter@example.com'),
          loadRequests: () async => [request],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Requested:'), findsOneWidget);
    expect(find.byKey(const ValueKey('my-request-date-sort')), findsOneWidget);
  });

  testWidgets('rental request completes while notification is pending', (
    tester,
  ) async {
    final notification = Completer<void>();
    var notificationStarted = false;
    DatabaseApi.testHandler = (method, uri, body) async {
      if (method == 'POST' && uri.path == '/api/rent-requests') {
        return {'id': 42};
      }
      if (method == 'GET' && uri.path == '/api/accounts/management-emails') {
        return ['manager@example.com'];
      }
      throw StateError('Unexpected API request: $method $uri');
    };
    addTearDown(() => DatabaseApi.testHandler = null);

    await tester.pumpWidget(
      MaterialApp(
        home: RentRequestScreen(
          unit: Unit(
            id: 2,
            code: 'UNIT-12345',
            plateNumber: 'ABC-123',
            name: 'Van A',
            passengerMax: 8,
            price: 125,
            pictureRef: '',
          ),
          account: Account(id: 1, email: 'renter@example.com'),
          loadDestinations: () async => [
            Destination(
              id: 3,
              code: 'DES-12345',
              from: 'Town A',
              to: 'Town B',
              kilometers: 42,
            ),
          ],
          loadDrivers: () async => const [
            DriverSummary(
              id: 20,
              accountCode: 'DRV-00020',
              name: 'Alex Driver',
              email: 'alex@example.com',
              ratingCount: 4,
              averageRating: 4.5,
            ),
          ],
          sendNotification:
              ({
                required recipients,
                required requesterEmail,
                required subject,
                required body,
              }) {
                notificationStarted = true;
                return notification.future;
              },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('request-destination-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('request-destination-3')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('request-driver-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('request-driver-20')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Submit rental request'));
    await tester.tap(find.text('Submit rental request'));
    await tester.pumpAndSettle();

    expect(find.text('Request submitted'), findsOneWidget);
    expect(
      find.textContaining('Management will be notified in the background.'),
      findsOneWidget,
    );
    expect(notificationStarted, isTrue);
    expect(notification.isCompleted, isFalse);

    notification.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('rental request driver picker searches and shows ratings', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: RentRequestScreen(
          unit: Unit(
            id: 2,
            code: 'UNIT-12345',
            plateNumber: 'ABC-123',
            name: 'Van A',
            passengerMax: 8,
            price: 125,
            pictureRef: '',
          ),
          account: Account(id: 1, email: 'renter@example.com'),
          loadDestinations: () async => [
            Destination(
              id: 3,
              code: 'DES-12345',
              from: 'Town A',
              to: 'Town B',
              kilometers: 42,
            ),
            Destination(
              id: 4,
              code: 'DES-54321',
              from: 'Town C',
              to: 'Town D',
              kilometers: 57,
            ),
          ],
          loadDrivers: () async => const [
            DriverSummary(
              id: 20,
              accountCode: 'DRV-00020',
              name: 'Alex Driver',
              email: 'alex@example.com',
              ratingCount: 4,
              averageRating: 4.5,
            ),
            DriverSummary(
              id: 21,
              accountCode: 'DRV-00021',
              name: 'Sam Driver',
              email: 'sam@example.com',
              ratingCount: 0,
              averageRating: null,
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Destination'), findsOneWidget);
    expect(find.text('Passengers'), findsOneWidget);
    expect(find.text('Rental days'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('request-destination-field')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('request-destination-search')),
      'town d',
    );
    await tester.pumpAndSettle();
    expect(find.text('Town C to Town D'), findsOneWidget);
    expect(find.text('Town A to Town B'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('request-destination-4')));
    await tester.pumpAndSettle();
    expect(find.text('Town C to Town D'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('request-driver-field')));
    await tester.pumpAndSettle();
    expect(find.text('4.5 (4)'), findsOneWidget);
    expect(find.byIcon(Icons.star_half), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('request-driver-search')),
      'sam',
    );
    await tester.pumpAndSettle();
    expect(find.text('Alex Driver'), findsNothing);
    expect(find.text('Sam Driver'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('request-driver-21')));
    await tester.pumpAndSettle();
    expect(find.text('Sam Driver'), findsOneWidget);
    expect(find.text('No ratings'), findsOneWidget);
  });

  testWidgets('request details show the selected rental information', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: RentRequestDetailScreen(
          request: const RentRequestDetails(
            id: 5,
            code: 'REQ-12345',
            passengerCount: 3,
            rate: 125.5,
            driverAccountId: 7,
            driverName: 'Taylor Driver',
            driverAverageRating: 4.5,
            driverRatingCount: 8,
            unitName: 'Van A',
            unitCode: 'UNIT-12345',
            plateNumber: 'ABC-123',
            destinationFrom: 'Town A',
            destinationTo: 'Town B',
            kilometers: 42,
            days: 2,
          ),
        ),
      ),
    );

    expect(find.text('REQ-12345'), findsOneWidget);
    expect(find.text('Van A'), findsOneWidget);
    expect(find.text('Taylor Driver'), findsOneWidget);
    expect(find.text('4.5 / 5 (8 ratings)'), findsOneWidget);
    expect(find.text('UNIT-12345'), findsOneWidget);
    expect(find.text('ABC-123'), findsOneWidget);
    expect(find.text('Town A to Town B'), findsOneWidget);
    expect(find.text('42 km'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.text('125.50'), findsOneWidget);
    expect(find.text('Rental days'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
  });
}
