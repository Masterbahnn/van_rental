import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:van_rental/services/session_manager.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('persists and clears the signed-in account id', () async {
    await SessionManager.saveAccountId(42);
    expect(await SessionManager.loadAccountId(), 42);

    await SessionManager.clear();
    expect(await SessionManager.loadAccountId(), isNull);
  });

  test('rejects invalid account ids', () {
    expect(SessionManager.saveAccountId(0), throwsArgumentError);
  });
}
