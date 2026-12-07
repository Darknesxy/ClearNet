import 'package:flutter/material.dart';
import 'core/theme/app_theme.dart';
import 'screens/navigation_shell.dart';
import 'state/app_state.dart';

void main() {
  runApp(const AdShieldApp());
}

class AdShieldApp extends StatefulWidget {
  const AdShieldApp({super.key});

  @override
  State<AdShieldApp> createState() => _AdShieldAppState();
}

class _AdShieldAppState extends State<AdShieldApp> {
  final AppState _appState = AppState();

  @override
  void initState() {
    super.initState();
    _appState.restoreSession();
  }

  @override
  void dispose() {
    _appState.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _appState,
      builder: (context, _) {
        return MaterialApp(
          title: 'AdShield',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: _appState.themeMode,
          home: NavigationShell(appState: _appState),
        );
      },
    );
  }
}
