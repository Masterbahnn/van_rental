import 'package:flutter/foundation.dart';

class AppBackgroundController extends ChangeNotifier {
  static const authenticationAsset = 'lib/assets/background1.jpg';
  static const operationsAsset = 'lib/assets/background2.jpg';
  static const defaultAsset = 'lib/assets/background.jpg';

  String _assetPath = authenticationAsset;

  String get assetPath => _assetPath;

  void showAuthentication() => _setAsset(authenticationAsset);

  void showForAccountType(String accountType) {
    final assetPath = switch (accountType) {
      'manager' || 'admin' || 'driver' => operationsAsset,
      _ => defaultAsset,
    };
    _setAsset(assetPath);
  }

  void _setAsset(String assetPath) {
    if (_assetPath == assetPath) return;
    _assetPath = assetPath;
    notifyListeners();
  }
}

final appBackgroundController = AppBackgroundController();
