import 'package:flutter/material.dart';

enum ProtectionStatus { disconnected, connecting, connected, paused }

class AppState extends ChangeNotifier {
  ThemeMode _themeMode = ThemeMode.dark;
  ProtectionStatus _protectionStatus = ProtectionStatus.disconnected;
  int _selectedNavIndex = 0;

  ThemeMode get themeMode => _themeMode;
  ProtectionStatus get protectionStatus => _protectionStatus;
  int get selectedNavIndex => _selectedNavIndex;

  bool get isProtected => _protectionStatus == ProtectionStatus.connected;

  void toggleTheme() {
    _themeMode =
        _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    notifyListeners();
  }

  void setNavIndex(int index) {
    _selectedNavIndex = index;
    notifyListeners();
  }

  /// Phase 1 UI-only toggle; Phase 2 will connect this to Kotlin VpnService.
  void toggleProtection() {
    if (_protectionStatus == ProtectionStatus.connected) {
      _protectionStatus = ProtectionStatus.disconnected;
    } else {
      _protectionStatus = ProtectionStatus.connected;
    }
    notifyListeners();
  }

  void pauseProtection() {
    if (_protectionStatus == ProtectionStatus.connected) {
      _protectionStatus = ProtectionStatus.paused;
      notifyListeners();
    }
  }
}
