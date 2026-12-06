import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:van_rental/database/account.dart';
import 'package:van_rental/screens/home.dart';

void main() {
  testWidgets('home shows account greeting and opens the main sections', (
    tester,
  ) async {
    final selectedTabs = <int>[];

    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          account: Account(
            id: 1,
            email: 'alex@example.com',
            firstName: 'Alex',
            lastName: 'User',
          ),
          onSelectTab: selectedTabs.add,
        ),
      ),
    );

    expect(find.text('Welcome!'), findsOneWidget);
    expect(find.text('Alex User'), findsOneWidget);
    expect(find.text('Available Units'), findsOneWidget);
    expect(find.text('Requested Rents'), findsOneWidget);

    await tester.tap(find.text('Available Units'));
    await tester.tap(find.text('Requested Rents'));

    expect(selectedTabs, [1, 2]);

    final feedbackCard = find.ancestor(
      of: find.text('Feedback'),
      matching: find.byType(ListTile),
    );
    await tester.ensureVisible(feedbackCard);
    await tester.pumpAndSettle();
    await tester.tap(feedbackCard);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Experience Feedback'), findsOneWidget);
    expect(find.text('Add feedback'), findsOneWidget);
  });
}
