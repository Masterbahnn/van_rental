import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppThemeController extends ChangeNotifier {
  static const _darkModeKey = 'dark_mode_enabled';

  ThemeMode _themeMode = ThemeMode.light;

  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;

  Future<void> load() async {
    final preferences = await SharedPreferences.getInstance();
    _themeMode = preferences.getBool(_darkModeKey) == true
        ? ThemeMode.dark
        : ThemeMode.light;
    notifyListeners();
  }

  Future<void> setDarkMode(bool enabled) async {
    final previousMode = _themeMode;
    final nextMode = enabled ? ThemeMode.dark : ThemeMode.light;
    _themeMode = nextMode;
    notifyListeners();

    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = await preferences.setBool(_darkModeKey, enabled);
      if (!saved) throw StateError('The theme preference could not be saved.');
    } catch (error, stackTrace) {
      _themeMode = previousMode;
      notifyListeners();
      Error.throwWithStackTrace(error, stackTrace);
    }
  }
}

final appThemeController = AppThemeController();
