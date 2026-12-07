import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:adshield/screens/applications/app_management_screen.dart';
import 'package:adshield/services/protection/vpn_service.dart';

class _FakeAppVpnService extends VpnService {
  final List<InstalledAppInfo> apps;
  final bool shouldThrow;
  List<String> lastBypassed = [];

  _FakeAppVpnService({this.apps = const [], this.shouldThrow = false});

  @override
  Future<List<InstalledAppInfo>> getInstalledApps() async {
    if (shouldThrow) throw Exception('Permission denied');
    return apps;
  }

  @override
  Future<bool> setBypassedApps(List<String> packages) async {
    lastBypassed = packages;
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('AppManagementScreen loads apps, persists bypass selection, and syncs VPN',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final vpn = _FakeAppVpnService(
      apps: const [
        InstalledAppInfo(appName: 'Browser', packageName: 'com.example.browser'),
        InstalledAppInfo(appName: 'Bank', packageName: 'com.example.bank'),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: AppManagementScreen(vpnService: vpn))),
    );
    await tester.pumpAndSettle();

    expect(find.text('Browser'), findsOneWidget);
    expect(find.text('Bank'), findsOneWidget);

    // Toggle Bank off (bypass VPN)
    await tester.tap(find.byType(Switch).last);
    await tester.pumpAndSettle();

    expect(vpn.lastBypassed, ['com.example.bank']);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('adshield_bypassed_apps'), ['com.example.bank']);
  });

  testWidgets('AppManagementScreen handles empty and error states', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AppManagementScreen(vpnService: _FakeAppVpnService())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No launcher apps discovered on this platform.'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppManagementScreen(
            key: const ValueKey('error'),
            vpnService: _FakeAppVpnService(shouldThrow: true),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Failed to load installed apps.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });
}
