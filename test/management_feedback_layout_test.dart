import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:van_rental/database/account.dart';
import 'package:van_rental/database/driver_rating.dart';
import 'package:van_rental/database/experience_rating.dart';
import 'package:van_rental/screens/management/feedback.dart';

void main() {
  testWidgets('feedback filters fit and switch on a small screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: FeedbackManagement(
          account: Account(id: 1, email: 'manager@example.com'),
          loadExperienceFeedback: () async => <ExperienceFeedback>[],
          loadDriverFeedback: () async => <DriverFeedbackDetails>[],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Experience type'), findsOneWidget);
    expect(find.byKey(const ValueKey('rating-filter-all')), findsOneWidget);

    await tester.tap(find.text('Drivers'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(
      find.byKey(const ValueKey('driver-feedback-search')),
      findsOneWidget,
    );
  });
}
