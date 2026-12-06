import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:van_rental/database/account.dart';
import 'package:van_rental/database/rent_request.dart';
import 'package:van_rental/database/unit.dart';
import 'package:van_rental/main.dart';
import 'package:van_rental/screens/rent_requests.dart';
import 'package:van_rental/screens/settings.dart';
import 'package:van_rental/screens/units.dart';
import 'package:van_rental/services/app_theme_controller.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await appThemeController.load();
  });

  testWidgets('dark mode setting updates and persists across the app', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SettingScreen(
          account: Account(id: 1, email: 'person@example.com'),
        ),
      ),
    );

    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();

    expect(appThemeController.isDarkMode, isTrue);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool('dark_mode_enabled'), isTrue);
    expect(find.text('Dark mode'), findsOneWidget);
  });

  test('dark mode preference is restored by a new controller', () async {
    final controller = AppThemeController();
    await controller.setDarkMode(true);

    final restoredController = AppThemeController();
    await restoredController.load();

    expect(restoredController.isDarkMode, isTrue);
  });

  testWidgets('theme changes propagate through the root app', (tester) async {
    await appThemeController.setDarkMode(false);
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    expect(
      Theme.of(tester.element(find.byType(Scaffold).first)).brightness,
      Brightness.light,
    );

    await appThemeController.setDarkMode(true);
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.byType(Scaffold).first)).brightness,
      Brightness.dark,
    );
  });

  testWidgets('unit cards organize vehicle details on a narrow screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: UnitScreen(
          account: Account(id: 1, email: 'person@example.com'),
          loadUnits: () async => [
            Unit(
              id: 2,
              name: 'Hiace Grandia',
              plateNumber: 'DAS-3455',
              passengerMax: 19,
              price: 15000,
              pictureRef: '',
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Hiace Grandia'), findsOneWidget);
    expect(find.text('19 passengers'), findsOneWidget);
    expect(find.text('Available'), findsOneWidget);
    expect(find.text('15000.00'), findsOneWidget);
    final exception = tester.takeException();
    expect(exception, isNull, reason: '$exception');
  });

  testWidgets('request cards separate route, unit, driver, and status', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: RentRequests(
          account: Account(id: 1, email: 'person@example.com'),
          loadRequests: () async => const [
            RentRequestDetails(
              id: 1,
              code: 'REQ-50265',
              passengerCount: 5,
              days: 1,
              rate: 15000,
              driverName: 'Alex Driver',
              unitName: 'Hiace Grandia',
              unitCode: 'UNIT-12345',
              plateNumber: 'DAS-3455',
              destinationFrom: 'Lucena',
              destinationTo: 'Lopez',
              kilometers: 84,
              status: 'Returned',
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('REQ-50265'), findsOneWidget);
    expect(find.text('Returned'), findsOneWidget);
    expect(find.text('Hiace Grandia'), findsOneWidget);
    expect(find.text('Lucena to Lopez'), findsOneWidget);
    expect(find.text('Driver: Alex Driver'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
