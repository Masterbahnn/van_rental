import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:van_rental/database/account.dart';
import 'package:van_rental/database/unit.dart';
import 'package:van_rental/screens/management/destination_form.dart';
import 'package:van_rental/screens/unit_info/info.dart';

void main() {
  testWidgets('destination form uses shared styling and validates fields', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: DestinationForm()));
    await tester.pumpAndSettle();

    expect(find.byType(Card), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(3));
    expect(tester.takeException(), isNull);

    final addButton = find.widgetWithText(ElevatedButton, 'Add destination');
    await tester.ensureVisible(addButton);
    await tester.tap(addButton);
    await tester.pumpAndSettle();
    expect(find.text('Starting point is required.'), findsOneWidget);
  });

  testWidgets('unit information retains details and rental action', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: UnitInfoScreen(
          unit: Unit(
            id: 1,
            code: 'UNIT-12345',
            plateNumber: 'ABC-123',
            name: 'Family Van',
            description: 'Comfortable transport.',
            passengerMax: 10,
            price: 2500,
            pictureRef: '',
          ),
          account: Account(id: 2, email: 'renter@example.com'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();

    expect(find.byType(Card), findsOneWidget);
    expect(find.text('Family Van'), findsOneWidget);
    expect(find.text('ABC-123'), findsOneWidget);
    expect(find.text('Comfortable transport.'), findsOneWidget);
    expect(find.text('Request rent'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
