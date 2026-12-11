import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:van_rental/database/database.dart';
import 'package:van_rental/forgot_password.dart';
import 'package:van_rental/login.dart';

void main() {
  tearDown(() => DatabaseApi.testHandler = null);

  testWidgets('password reset verifies the email code before saving', (
    tester,
  ) async {
    final paths = <String>[];
    DatabaseApi.testHandler = (method, uri, body) async {
      expect(method, 'POST');
      paths.add(uri.path);
      return switch (uri.path) {
        '/api/auth/forgot-password' => {'sent': true},
        '/api/auth/verify-password-reset-code' => {'valid': true},
        '/api/auth/reset-password' => {'reset': true},
        _ => throw StateError('Unexpected endpoint: ${uri.path}'),
      };
    };

    await tester.pumpWidget(const MaterialApp(home: Login()));
    await tester.pumpAndSettle();
    expect(find.text('Forgot password?'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Forgot password?')).dy,
      lessThan(tester.getTopLeft(find.text('Login')).dy),
    );
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    expect(find.byType(ForgotPassword), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField).first,
      'user@example.com',
    );
    await tester.tap(find.text('Send reset code'));
    await tester.pumpAndSettle();
    expect(find.text('Verify code'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).last, '123456');
    await tester.tap(find.text('Verify code'));
    await tester.pumpAndSettle();
    expect(find.text('New password'), findsOneWidget);
    expect(find.text('Confirm new password'), findsOneWidget);

    final fields = find.byType(TextFormField);
    await tester.ensureVisible(fields.at(2));
    await tester.enterText(fields.at(2), 'NewPassword123');
    await tester.ensureVisible(fields.at(3));
    await tester.enterText(fields.at(3), 'Different123');
    await tester.ensureVisible(find.text('Save new password'));
    await tester.tap(find.text('Save new password'));
    await tester.pumpAndSettle();
    expect(find.text('Passwords do not match.'), findsOneWidget);
    expect(paths, [
      '/api/auth/forgot-password',
      '/api/auth/verify-password-reset-code',
    ]);

    await tester.ensureVisible(fields.at(3));
    await tester.enterText(fields.at(3), 'NewPassword123');
    await tester.ensureVisible(find.text('Save new password'));
    await tester.tap(find.text('Save new password'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Password updated'), findsOneWidget);
    expect(paths.last, '/api/auth/reset-password');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.byType(Login), findsOneWidget);
  });
}
