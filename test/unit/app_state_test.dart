import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:adshield/state/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AppState', () {
    test('initial state is disconnected and dark mode', () {
      final state = AppState();
      expect(state.protectionStatus, ProtectionStatus.disconnected);
      expect(state.isProtected, isFalse);
      expect(state.themeMode, ThemeMode.dark);
    });

    test('toggleProtection switches between disconnected and connected', () async {
      final state = AppState();
      await state.toggleProtection();
      expect(state.protectionStatus, ProtectionStatus.connected);
      expect(state.isProtected, isTrue);

      await state.toggleProtection();
      expect(state.protectionStatus, ProtectionStatus.disconnected);
      expect(state.isProtected, isFalse);
    });

    test('toggleTheme switches between dark and light', () {
      final state = AppState();
      state.toggleTheme();
      expect(state.themeMode, ThemeMode.light);
      state.toggleTheme();
      expect(state.themeMode, ThemeMode.dark);
    });
  });
}
