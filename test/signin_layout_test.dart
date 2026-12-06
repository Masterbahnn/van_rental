import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:van_rental/app_colors.dart';
import 'package:van_rental/login.dart';
import 'package:van_rental/signin.dart';

void main() {
  testWidgets('sign-in form scrolls on a small screen without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: SignIn()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(ListView), findsOneWidget);
    await tester.ensureVisible(find.byType(TextFormField).last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('login screen fits on a small screen without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: Login()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Log in'), findsOneWidget);
    expect(find.text('Van Transport\nRental System'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);

    final emailInput = tester.widget<InputDecorator>(
      find.descendant(
        of: find.byType(TextFormField).first,
        matching: find.byType(InputDecorator),
      ),
    );
    final focusedBorder =
        emailInput.decoration.focusedBorder! as OutlineInputBorder;
    expect(focusedBorder.borderSide.color, appBrandColor);

    final loginButton = tester.widget<ElevatedButton>(
      find.byType(ElevatedButton),
    );
    expect(
      loginButton.style!.backgroundColor!.resolve({}),
      const Color(0xFFF0F0F3),
    );
  });
}
