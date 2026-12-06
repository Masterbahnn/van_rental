import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:van_rental/app_scroll_behavior.dart';

void main() {
  testWidgets('vertical scroll views get a scrollbar on mobile', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const AppScrollBehavior(),
        home: SizedBox(
          height: 100,
          child: ListView(children: const [SizedBox(height: 1000)]),
        ),
      ),
    );

    expect(find.byType(Scrollbar), findsOneWidget);
  });

  testWidgets('horizontal scroll views do not get a vertical scrollbar', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const AppScrollBehavior(),
        home: SizedBox(
          height: 100,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: const [SizedBox(width: 1000)],
          ),
        ),
      ),
    );

    expect(find.byType(Scrollbar), findsNothing);
  });
}
