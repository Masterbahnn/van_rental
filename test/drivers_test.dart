import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:van_rental/database/account.dart';
import 'package:van_rental/database/driver_rating.dart';
import 'package:van_rental/database/experience_rating.dart';
import 'package:van_rental/screens/drivers.dart';
import 'package:van_rental/screens/feedback_experience.dart';
import 'package:van_rental/screens/management/feedback.dart';

void main() {
  testWidgets('driver list shows ratings and sorts and filters by stars', (
    tester,
  ) async {
    final drivers = [
      const DriverSummary(
        id: 1,
        accountCode: 'DRV-00001',
        name: 'Zoe Driver',
        email: 'zoe@example.com',
        ratingCount: 2,
        averageRating: 4.8,
      ),
      const DriverSummary(
        id: 2,
        accountCode: 'DRV-00002',
        name: 'Alex Driver',
        email: 'alex@example.com',
        ratingCount: 4,
        averageRating: 3.5,
      ),
      const DriverSummary(
        id: 3,
        accountCode: 'DRV-00003',
        name: 'Morgan Driver',
        email: 'morgan@example.com',
        ratingCount: 0,
        averageRating: null,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: DriverListScreen(
          currentAccount: Account(id: 10, email: 'client@example.com'),
          loadDrivers: (_) async => drivers,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('4.8 (2)'), findsOneWidget);
    expect(find.text('3.5 (4)'), findsOneWidget);
    expect(find.text('No ratings'), findsOneWidget);
    expect(find.byIcon(Icons.star_half), findsNWidgets(2));
    expect(
      tester.getTopLeft(find.text('Alex Driver')).dy,
      lessThan(tester.getTopLeft(find.text('Morgan Driver')).dy),
    );

    await tester.tap(find.byKey(const ValueKey('driver-rating-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('4+ stars'));
    await tester.pumpAndSettle();
    expect(find.text('Zoe Driver'), findsOneWidget);
    expect(find.text('Alex Driver'), findsNothing);
    expect(find.text('Morgan Driver'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('driver-rating-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Any rating'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('driver-sort-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Highest rated'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Zoe Driver')).dy,
      lessThan(tester.getTopLeft(find.text('Alex Driver')).dy),
    );
    expect(
      tester.getTopLeft(find.text('Alex Driver')).dy,
      lessThan(tester.getTopLeft(find.text('Morgan Driver')).dy),
    );

    await tester.enterText(
      find.byKey(const ValueKey('driver-search')),
      'morgan',
    );
    await tester.pumpAndSettle();
    expect(find.text('Morgan Driver'), findsOneWidget);
    expect(find.text('Zoe Driver'), findsNothing);
  });

  testWidgets(
    'driver information shows profile and account code, not password',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: DriverInfoScreen(
            driver: Account(
              id: 2,
              accountCode: 'DRV-12345',
              accountType: 'driver',
              email: 'driver@example.com',
              firstName: 'Alex',
              lastName: 'Driver',
              contactNo: '1234567890',
              address: 'Example Street',
            ),
            currentAccount: Account(
              id: 1,
              email: 'client@example.com',
              firstName: 'Casey',
              lastName: 'Customer',
            ),
          ),
        ),
      );

      expect(find.text('Alex Driver'), findsOneWidget);
      expect(find.text('DRV-12345'), findsOneWidget);
      expect(find.text('driver@example.com'), findsOneWidget);
      expect(find.text('1234567890'), findsOneWidget);
      expect(find.text('Example Street'), findsOneWidget);
      expect(find.textContaining('Password'), findsNothing);
      expect(find.text('Driver feedback'), findsOneWidget);
      expect(find.text('Rate'), findsOneWidget);

      await tester.tap(find.text('Rate'));
      await tester.pumpAndSettle();
      expect(find.text('Feedback for Alex Driver'), findsOneWidget);
      expect(find.text('Submit feedback'), findsOneWidget);
    },
  );

  testWidgets(
    'experience feedback screen shows the feedback list and add action',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: FeedbackExperienceScreen(
            currentAccount: Account(id: 1, email: 'client@example.com'),
          ),
        ),
      );

      expect(find.text('Experience Feedback'), findsOneWidget);
      expect(find.text('Add feedback'), findsOneWidget);
    },
  );

  testWidgets('experience feedback filters fit on a small screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: FeedbackExperienceScreen(
          currentAccount: Account(id: 1, email: 'client@example.com'),
          loadFeedback: () async => <ExperienceFeedback>[],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(
      find.byKey(const ValueKey('experience-feedback-search')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('rating-filter-all')), findsOneWidget);
    expect(find.text('None available yet.'), findsOneWidget);
    expect(find.text('Add feedback'), findsOneWidget);
  });

  testWidgets('experience feedback can be searched and filtered', (
    tester,
  ) async {
    final feedback = [
      const ExperienceFeedback(
        id: 1,
        raterAccountId: 10,
        raterName: 'Casey Customer',
        raterEmail: 'casey@example.com',
        rating: 5,
        experienceType: 'visit',
        description: 'Helpful staff at the terminal',
      ),
      const ExperienceFeedback(
        id: 2,
        raterAccountId: 11,
        raterName: 'Jordan Customer',
        raterEmail: 'jordan@example.com',
        rating: 2,
        experienceType: 'transaction',
        description: 'Slow payment process',
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: FeedbackExperienceScreen(
          currentAccount: Account(id: 1, email: 'client@example.com'),
          loadFeedback: () async => feedback,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Helpful staff at the terminal'), findsOneWidget);
    expect(find.text('Slow payment process'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('experience-feedback-search')),
      'casey',
    );
    await tester.pumpAndSettle();
    expect(find.text('Helpful staff at the terminal'), findsOneWidget);
    expect(find.text('Slow payment process'), findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey('experience-feedback-search')),
      '',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('experience-type-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('visit').last);
    await tester.pumpAndSettle();
    expect(find.text('Helpful staff at the terminal'), findsOneWidget);
    expect(find.text('Slow payment process'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('experience-type-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All types').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('rating-filter-2')));
    await tester.pumpAndSettle();
    expect(find.text('Helpful staff at the terminal'), findsNothing);
    expect(find.text('Slow payment process'), findsOneWidget);
  });

  testWidgets(
    'management feedback filters by type and stars and searches drivers',
    (tester) async {
      final experienceFeedback = [
        const ExperienceFeedback(
          id: 1,
          raterAccountId: 10,
          raterName: 'Casey',
          raterEmail: '',
          rating: 5,
          experienceType: 'experience',
          description: 'Great overall',
        ),
        const ExperienceFeedback(
          id: 2,
          raterAccountId: 11,
          raterName: 'Jordan',
          raterEmail: '',
          rating: 2,
          experienceType: 'visit',
          description: 'Short visit',
        ),
        const ExperienceFeedback(
          id: 3,
          raterAccountId: 12,
          raterName: 'Riley',
          raterEmail: '',
          rating: 4,
          experienceType: 'visit',
          description: 'Long visit',
        ),
      ];
      final driverFeedback = [
        const DriverFeedbackDetails(
          id: 1,
          raterAccountId: 10,
          raterName: 'Casey',
          raterEmail: '',
          driverAccountId: 20,
          driverName: 'Alex Driver',
          rating: 5,
          description: 'Excellent service',
        ),
        const DriverFeedbackDetails(
          id: 2,
          raterAccountId: 11,
          raterName: 'Jordan',
          raterEmail: '',
          driverAccountId: 21,
          driverName: 'Morgan Driver',
          rating: 2,
          description: 'Good trip',
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: FeedbackManagement(
            account: Account(id: 1, email: 'manager@example.com'),
            loadExperienceFeedback: () async => experienceFeedback,
            loadDriverFeedback: () async => driverFeedback,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('All types'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('visit').last);
      await tester.pumpAndSettle();
      expect(find.text('Great overall'), findsNothing);
      expect(find.text('Short visit'), findsOneWidget);
      expect(find.text('Long visit'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('rating-filter-2')));
      await tester.pumpAndSettle();
      expect(find.text('Short visit'), findsOneWidget);
      expect(find.text('Long visit'), findsNothing);

      await tester.tap(find.text('Drivers'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('rating-filter-5')));
      await tester.pumpAndSettle();
      expect(find.text('Alex Driver'), findsOneWidget);
      expect(find.text('Morgan Driver'), findsNothing);

      await tester.enterText(
        find.byKey(const ValueKey('driver-feedback-search')),
        'morgan',
      );
      await tester.pumpAndSettle();
      expect(find.text('Alex Driver'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('rating-filter-2')));
      await tester.pumpAndSettle();
      expect(find.text('Morgan Driver'), findsOneWidget);
      expect(find.text('Alex Driver'), findsNothing);
    },
  );
}
