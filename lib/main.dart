import 'package:flutter/material.dart';

import 'app_scroll_behavior.dart';
import 'auth_gate.dart';
import 'services/app_background_controller.dart';
import 'services/app_theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Object? themeLoadError;
  try {
    await appThemeController.load();
  } catch (error) {
    themeLoadError = error;
  }
  runApp(MyApp(themeLoadError: themeLoadError));
}

class MyApp extends StatelessWidget {
  final Object? themeLoadError;

  const MyApp({super.key, this.themeLoadError});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appThemeController,
      builder: (context, _) => MaterialApp(
        title: 'Van Transport Rental System',
        scrollBehavior: const AppScrollBehavior(),
        theme: _buildTheme(Brightness.light),
        darkTheme: _buildTheme(Brightness.dark),
        themeMode: appThemeController.themeMode,
        builder: (context, child) => AnimatedBuilder(
          animation: appBackgroundController,
          builder: (context, _) => Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(appBackgroundController.assetPath, fit: BoxFit.cover),
              ColoredBox(
                color: appThemeController.isDarkMode
                    ? const Color(0xCC000000)
                    : const Color(0xCCFFFFFF),
              ),
              ?child,
            ],
          ),
        ),
        home: AuthGate(themeLoadError: themeLoadError),
      ),
    );
  }
}

ThemeData _buildTheme(Brightness brightness) {
  final colorScheme = ColorScheme.fromSeed(
    seedColor: const Color.fromARGB(255, 251, 255, 191),
    brightness: brightness,
  );
  final inputBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
  );

  return ThemeData(
    colorScheme: colorScheme,
    brightness: brightness,
    useMaterial3: true,
    scaffoldBackgroundColor: Colors.transparent,
    scrollbarTheme: const ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(Color(0xFF777777)),
      thickness: WidgetStatePropertyAll(4),
      radius: Radius.circular(8),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: brightness == Brightness.dark
          ? const Color(0xE6333333)
          : const Color(0xE6FFFFFF),
      border: inputBorder,
      enabledBorder: inputBorder.copyWith(
        borderSide: BorderSide(color: colorScheme.outline),
      ),
      focusedBorder: inputBorder.copyWith(
        borderSide: BorderSide(color: colorScheme.primary, width: 2),
      ),
      errorBorder: inputBorder.copyWith(
        borderSide: BorderSide(color: colorScheme.error),
      ),
      focusedErrorBorder: inputBorder.copyWith(
        borderSide: BorderSide(color: colorScheme.error, width: 2),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    ),
  );
}
