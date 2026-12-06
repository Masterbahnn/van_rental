import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:van_rental/services/app_errors.dart';

void main() {
  test('shows sanitized diagnostics to all account types', () {
    expect(
      formatAppError(
        code: AppErrorCodes.requestSubmit,
        message: 'Unable to submit your rental request.',
        error: Exception("password='plain text' token=private-value"),
      ),
      '[VRS-RENT-002] Unable to submit your rental request.\n'
      'Details: Exception: password=[redacted] token=[redacted]',
    );
  });

  testWidgets('keeps diagnostic details collapsed until requested', (
    tester,
  ) async {
    final message = formatAppError(
      code: AppErrorCodes.accountLookup,
      message: 'Unable to verify your sign-in details.',
      error: Exception("password='plain text'"),
    );
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: AppErrorMessage(message))),
    );

    expect(find.text('Show details'), findsOneWidget);
    expect(find.textContaining('plain text'), findsNothing);

    await tester.tap(find.text('Show details'));
    await tester.pumpAndSettle();

    expect(find.textContaining('password=[redacted]'), findsOneWidget);
    expect(find.textContaining('plain text'), findsNothing);
  });
}
