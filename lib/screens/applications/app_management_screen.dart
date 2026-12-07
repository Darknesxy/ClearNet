import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/protection/vpn_service.dart';

class AppManagementScreen extends StatefulWidget {
  final VpnService vpnService;

  const AppManagementScreen({super.key, required this.vpnService});

  @override
  State<AppManagementScreen> createState() => _AppManagementScreenState();
}

class _AppManagementScreenState extends State<AppManagementScreen> {
  static const String _prefsKey = 'adshield_bypassed_apps';

  List<InstalledAppInfo> _apps = [];
  Set<String> _bypassedPackages = {};
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadAppsAndPrefs();
  }

  Future<void> _loadAppsAndPrefs() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(_prefsKey) ?? [];
      final apps = await widget.vpnService.getInstalledApps();
      if (!mounted) return;
      setState(() {
        _bypassedPackages = saved.toSet();
        _apps = apps;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Failed to load installed apps.';
        _isLoading = false;
      });
    }
  }

  Future<void> _toggleApp(String packageName, bool useVpn) async {
    final next = Set<String>.from(_bypassedPackages);
    if (useVpn) {
      next.remove(packageName);
    } else {
      next.add(packageName);
    }

    setState(() => _bypassedPackages = next);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_prefsKey, next.toList());
    await widget.vpnService.setBypassedApps(next.toList());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _loadAppsAndPrefs,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (_apps.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.apps_outlined, size: 48),
              const SizedBox(height: 12),
              const Text('No launcher apps discovered on this platform.'),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _loadAppsAndPrefs,
                icon: const Icon(Icons.refresh),
                label: const Text('Refresh'),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _apps.length,
      itemBuilder: (context, index) {
        final app = _apps[index];
        final isProtected = !_bypassedPackages.contains(app.packageName);
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: SwitchListTile(
            secondary: app.iconBase64.isNotEmpty
                ? Image.memory(
                    base64Decode(app.iconBase64),
                    width: 36,
                    height: 36,
                    errorBuilder: (_, _, _) => const Icon(Icons.android),
                  )
                : const Icon(Icons.android),
            title: Text(app.appName),
            subtitle: Text(
              '${app.packageName} • ${isProtected ? 'Protected' : 'Bypassed (Excluded from VPN)'}',
            ),
            value: isProtected,
            onChanged: (val) => _toggleApp(app.packageName, val),
          ),
        );
      },
    );
  }
}
