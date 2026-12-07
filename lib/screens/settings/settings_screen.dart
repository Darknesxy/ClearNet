import 'package:flutter/material.dart';
import '../../state/app_state.dart';

class SettingsScreen extends StatelessWidget {
  final AppState appState;

  const SettingsScreen({super.key, required this.appState});

  static const List<String> _dnsOptions = ['1.1.1.1', '8.8.8.8', '9.9.9.9'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (appState.isSettingsLoading) const LinearProgressIndicator(),
        if (appState.settingsError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              appState.settingsError!,
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
        Card(
          child: Column(
            children: [
              SwitchListTile(
                secondary: const Icon(Icons.dark_mode_outlined),
                title: const Text('Dark Theme'),
                subtitle: const Text('Synced with your ClearNet account'),
                value: appState.themeMode == ThemeMode.dark,
                onChanged: (_) => appState.toggleTheme(),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.dns_outlined),
                title: const Text('Upstream DNS Resolver'),
                subtitle: Text(appState.dnsUpstream),
                trailing: DropdownButton<String>(
                  value: _dnsOptions.contains(appState.dnsUpstream)
                      ? appState.dnsUpstream
                      : '1.1.1.1',
                  underline: const SizedBox.shrink(),
                  items: _dnsOptions
                      .map((dns) => DropdownMenuItem(value: dns, child: Text(dns)))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) {
                      appState.updateSettings(dnsUpstream: val);
                    }
                  },
                ),
              ),
              const Divider(height: 1),
              SwitchListTile(
                secondary: const Icon(Icons.power_settings_new),
                title: const Text('Auto-Start Preference'),
                subtitle: const Text('Optional future boot integration'),
                value: appState.autoStart,
                onChanged: (val) => appState.updateSettings(autoStart: val),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
