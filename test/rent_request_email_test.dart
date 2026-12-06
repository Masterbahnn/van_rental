import 'package:flutter_test/flutter_test.dart';
import 'package:van_rental/database/account.dart';
import 'package:van_rental/database/destination.dart';
import 'package:van_rental/database/rent_request.dart';
import 'package:van_rental/database/unit.dart';
import 'package:van_rental/services/rent_request_email.dart';

void main() {
  test('system notification email is included once', () {
    final recipients = Account.notificationRecipients([
      'manager@example.com',
      'JAKElakEShore250@gmail.com',
    ]);

    expect(recipients, contains(Account.systemNotificationEmail));
    expect(
      recipients.where(
        (email) =>
            email.toLowerCase() ==
            Account.systemNotificationEmail.toLowerCase(),
      ),
      hasLength(1),
    );
  });

  test('email draft includes both recipients and request details', () {
    final requester = Account(
      id: 1,
      email: 'renter@example.com',
      firstName: 'Alex',
      lastName: 'Renter',
      contactNo: '1234567890',
    );
    final request = RentRequest(
      code: 'REQ-12345',
      accountId: requester.id,
      unitId: 2,
      destinationId: 3,
      passengerCount: 4,
      days: 2,
      rate: 125,
      driverAccountId: 7,
    );
    final unit = Unit(
      code: 'UNIT-12345',
      plateNumber: 'ABC123',
      name: 'Van A',
      passengerMax: 8,
      price: 125,
      pictureRef: '',
    );
    final destination = Destination(
      code: 'DES-12345',
      from: 'Town A',
      to: 'Town B',
      kilometers: 42,
    );

    final uri = buildRentRequestEmailUri(
      requester: requester,
      managementEmails: ['manager@example.com', 'admin@example.com'],
      request: request,
      unit: unit,
      destination: destination,
      driverName: 'Taylor Driver',
    );

    expect(uri.scheme, 'mailto');
    expect(uri.path, 'renter@example.com');
    expect(uri.queryParameters['cc'], 'manager@example.com,admin@example.com');
    expect(uri.queryParameters['subject'], 'Rental request REQ-12345');
    expect(uri.queryParameters['body'], contains('Van A (UNIT-12345)'));
    expect(uri.queryParameters['body'], contains('Driver: Taylor Driver'));
    expect(uri.queryParameters['body'], contains('Town A to Town B'));
    expect(uri.queryParameters['body'], contains('Passengers: 4'));
    expect(uri.queryParameters['body'], contains('Rental days: 2'));
  });

  test('decision email identifies approved requests and includes total', () {
    const request = RentRequestDetails(
      id: 5,
      code: 'REQ-12345',
      passengerCount: 3,
      days: 2,
      rate: 125.5,
      customerName: 'Alex Renter',
      unitName: 'Van A',
      unitCode: 'UNIT-12345',
      plateNumber: 'ABC-123',
      destinationFrom: 'Town A',
      destinationTo: 'Town B',
      kilometers: 42,
    );

    final email = buildRentRequestDecisionEmail(
      request: request,
      approved: true,
      notes: 'Ready for pickup',
      assignedDriverName: 'Jordan Driver',
    );

    expect(email.subject, 'Rental request REQ-12345 approved');
    expect(email.body, contains('Hello Alex Renter,'));
    expect(email.body, contains('has been approved'));
    expect(email.body, contains('Rental total: 251.00'));
    expect(email.body, contains('Assigned driver: Jordan Driver'));
    expect(email.body, contains('Notes: Ready for pickup'));
  });

  test('decision email identifies denied requests without approval total', () {
    const request = RentRequestDetails(
      id: 5,
      code: 'REQ-12345',
      passengerCount: 3,
      days: 2,
      rate: 125.5,
      unitName: 'Van A',
      unitCode: 'UNIT-12345',
      plateNumber: 'ABC-123',
      destinationFrom: 'Town A',
      destinationTo: 'Town B',
      kilometers: 42,
    );

    final email = buildRentRequestDecisionEmail(
      request: request,
      approved: false,
      notes: 'Requested dates are unavailable',
    );

    expect(email.subject, 'Rental request REQ-12345 denied');
    expect(
      email.body,
      contains('Your rental request REQ-12345 has been denied.'),
    );
    expect(email.body, contains('Notes: Requested dates are unavailable'));
    expect(email.body, isNot(contains('Rental total:')));
  });
}
