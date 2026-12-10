import 'package:flutter_test/flutter_test.dart';
import 'package:van_rental/database/database.dart';
import 'package:van_rental/database/destination.dart';
import 'package:van_rental/database/driver_rating.dart';
import 'package:van_rental/database/experience_rating.dart';
import 'package:van_rental/database/rent_completed.dart';
import 'package:van_rental/database/rent_request.dart';
import 'package:van_rental/database/unit.dart';

void main() {
  test(
    'generates destination, unit, and request codes in the expected format',
    () {
      final destination = Destination(from: 'A', to: 'B', kilometers: 1);
      final unit = Unit(
        plateNumber: 'ABC123',
        name: 'Van',
        passengerMax: 1,
        price: 1,
        pictureRef: 'van.png',
      );
      final request = RentRequest(
        accountId: 1,
        unitId: 1,
        destinationId: 1,
        driverAccountId: 2,
        passengerCount: 1,
        days: 1,
        rate: 1,
      );

      expect(destination.code, matches(RegExp(r'^DES-\d{5}$')));
      expect(unit.code, matches(RegExp(r'^UNIT-\d{5}$')));
      expect(request.code, matches(RegExp(r'^REQ-\d{5}$')));
    },
  );

  test('record codes contain a zero-padded five digit random part', () {
    expect(generateRecordCode('TEST'), matches(RegExp(r'^TEST-\d{5}$')));
  });

  test('rental requests require a valid driver account ID', () async {
    final request = RentRequest(
      accountId: 1,
      unitId: 1,
      destinationId: 1,
      driverAccountId: 0,
      passengerCount: 1,
      days: 1,
      rate: 1,
    );

    await expectLater(request.add(), throwsArgumentError);
  });

  test(
    'feedback models reject ratings outside the one-to-five range',
    () async {
      final experience = ExperienceRating(
        raterAccountId: 1,
        rating: 6,
        experienceType: 'Rental service',
      );
      final driver = DriverRating(
        raterAccountId: 1,
        driverAccountId: 2,
        rating: 0,
      );

      await expectLater(experience.add(), throwsArgumentError);
      await expectLater(driver.add(), throwsArgumentError);

      final unsupportedType = ExperienceRating(
        raterAccountId: 1,
        rating: 5,
        experienceType: 'rental service',
      );
      await expectLater(unsupportedType.add(), throwsArgumentError);
    },
  );

  test('driver feedback lookup rejects invalid driver IDs', () {
    expect(() => DriverRating.fetchForDriver(0), throwsArgumentError);
  });

  test('rental decision notes fit the database column limit', () async {
    await expectLater(
      RentCompleted.recordDecision(
        requestId: 1,
        unitId: 1,
        status: 'Denied',
        notes: List.filled(256, 'x').join(),
      ),
      throwsArgumentError,
    );
  });

  test(
    'driver confirmation requires a waiting rental and valid driver',
    () async {
      final rent = RentCompleted(
        id: 8,
        requestId: 3,
        amountTendered: 100,
        unitStatus: 'Occupied',
      );

      await expectLater(
        rent.confirmByDriver(driverAccountId: 7, accepted: true),
        throwsStateError,
      );
      await expectLater(
        rent.confirmByDriver(driverAccountId: 0, accepted: true),
        throwsArgumentError,
      );
    },
  );

  test('manager must assign a driver before requesting confirmation', () async {
    await expectLater(
      RentCompleted.recordDecision(
        requestId: 3,
        unitId: 4,
        status: 'Waiting Driver Confirmation',
      ),
      throwsArgumentError,
    );
  });

  test(
    'pending driver confirmation requests use the scoped API query',
    () async {
      Uri? requestedUri;
      DatabaseApi.testHandler = (method, uri, body) async {
        requestedUri = uri;
        return [];
      };
      addTearDown(() => DatabaseApi.testHandler = null);

      await RentCompleted.fetchPendingConfirmations(7);

      expect(requestedUri?.path, '/api/rent-completed');
      expect(requestedUri?.queryParameters['scope'], 'confirmations');
    },
  );
}
