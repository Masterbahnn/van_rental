import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:van_rental/database/database.dart';
import 'package:van_rental/login.dart';
import 'package:van_rental/signin.dart';

void main() {
  tearDown(() => DatabaseApi.testHandler = null);

  testWidgets('login autofills credentials and Enter submits the form', (
    tester,
  ) async {
    Map<String, dynamic>? submittedCredentials;
    DatabaseApi.testHandler = (method, uri, body) async {
      expect(method, 'POST');
      expect(uri.path, '/api/auth/login');
      submittedCredentials = body;
      throw const ApiException(401, 'Invalid credentials');
    };

    await tester.pumpWidget(const MaterialApp(home: Login()));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    final emailField = tester.widget<TextField>(
      find.descendant(of: fields.at(0), matching: find.byType(TextField)),
    );
    final passwordField = tester.widget<TextField>(
      find.descendant(of: fields.at(1), matching: find.byType(TextField)),
    );
    expect(emailField.autofillHints, contains(AutofillHints.email));
    expect(passwordField.autofillHints, contains(AutofillHints.password));
    expect(passwordField.textInputAction, TextInputAction.done);

    await tester.enterText(fields.at(0), 'driver@example.com');
    await tester.enterText(fields.at(1), 'Password123');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    expect(submittedCredentials, {
      'email': 'driver@example.com',
      'password': 'Password123',
    });
  });

  testWidgets('signup offers email and new-password autofill', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SignIn()));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    final emailField = tester.widget<TextField>(
      find.descendant(of: fields.at(0), matching: find.byType(TextField)),
    );
    final passwordField = tester.widget<TextField>(
      find.descendant(of: fields.at(5), matching: find.byType(TextField)),
    );
    final confirmPasswordField = tester.widget<TextField>(
      find.descendant(of: fields.at(6), matching: find.byType(TextField)),
    );

    expect(emailField.autofillHints, contains(AutofillHints.email));
    expect(passwordField.autofillHints, contains(AutofillHints.newPassword));
    expect(
      confirmPasswordField.autofillHints,
      contains(AutofillHints.newPassword),
    );
    expect(find.byType(AutofillGroup), findsOneWidget);
  });
}
