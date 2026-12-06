import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:van_rental/database/account.dart';
import 'package:van_rental/screens/settings.dart';
import 'package:van_rental/screens/settings/about.dart';
import 'package:van_rental/screens/settings/change_password.dart';
import 'package:van_rental/screens/settings/edit_account.dart';

void main() {
  testWidgets('settings About entry opens application information', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SettingScreen(
          account: Account(id: 1, email: 'person@example.com'),
        ),
      ),
    );
    expect(find.byType(Icon), findsOneWidget);
    expect(find.byIcon(Icons.dark_mode_outlined), findsOneWidget);

    await tester.tap(find.text('About'));
    await tester.pumpAndSettle();

    expect(find.byType(AboutScreen), findsOneWidget);
    expect(find.byType(Icon), findsNothing);
    expect(find.byIcon(Icons.airport_shuttle_rounded), findsNothing);
    expect(find.byIcon(Icons.person_outline), findsNothing);
    expect(find.byIcon(Icons.local_shipping_outlined), findsNothing);
    expect(find.byIcon(Icons.admin_panel_settings_outlined), findsNothing);
    expect(find.text('Van Rental Transportation System'), findsOneWidget);
    expect(find.text('For renters'), findsOneWidget);
    expect(find.text('For drivers'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('For managers and administrators'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('For managers and administrators'), findsOneWidget);
  });

  testWidgets('driver settings provide a driver management entry', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SettingScreen(
          account: Account(
            id: 7,
            email: 'driver@example.com',
            accountType: 'driver',
          ),
        ),
      ),
    );

    expect(find.text('Driver Management'), findsOneWidget);
    expect(find.text('Management Dashboard'), findsNothing);
  });

  testWidgets('edit account rejects an invalid email before saving', (
    tester,
  ) async {
    final account = Account(
      id: 1,
      email: 'person@example.com',
      firstName: 'Alex',
      lastName: 'User',
      contactNo: '12345678901',
      address: 'Example Street',
    );

    await tester.pumpWidget(
      MaterialApp(home: EditAccountScreen(account: account)),
    );
    await tester.enterText(find.byType(TextFormField).first, 'not-an-email');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Save changes'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a valid email address.'), findsOneWidget);
  });

  testWidgets('change password requires a current password', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ChangePasswordScreen(
          account: Account(id: 1, email: 'person@example.com'),
        ),
      ),
    );
    expect(find.byType(Card), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(3));
    await tester.tap(find.widgetWithText(ElevatedButton, 'Change password'));
    await tester.pumpAndSettle();

    expect(find.text('Current password is required.'), findsOneWidget);
    expect(find.text('New password is required.'), findsOneWidget);
    expect(find.text('Please confirm your new password.'), findsOneWidget);
  });

  testWidgets('change password rejects mismatched confirmation', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ChangePasswordScreen(
          account: Account(id: 1, email: 'person@example.com'),
        ),
      ),
    );
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Current123');
    await tester.enterText(fields.at(1), 'NewPassword1');
    await tester.enterText(fields.at(2), 'Different1');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Change password'));
    await tester.pumpAndSettle();

    expect(find.text('Passwords do not match.'), findsOneWidget);
  });
}
