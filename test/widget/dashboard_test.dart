import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:adshield/main.dart';
import 'package:adshield/screens/dashboard/dashboard_screen.dart';
import 'package:adshield/screens/statistics/statistics_screen.dart';
import 'package:adshield/services/api/api_client.dart';
import 'package:adshield/services/protection/vpn_service.dart';
import 'package:adshield/state/app_state.dart';
import '../unit/api_client_test.dart';

class _StreamVpnService extends VpnService {
  final StreamController<VpnStatsEvent> controller =
      StreamController<VpnStatsEvent>.broadcast();

  @override
  Stream<VpnStatsEvent> get events => controller.stream;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const methodChannel = MethodChannel('com.clearnet.adshield/vpn_control');
  const eventChannel = MethodChannel('com.clearnet.adshield/vpn_events');

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(methodChannel, (MethodCall call) async {
      switch (call.method) {
        case 'startProtection':
        case 'stopProtection':
          return true;
        case 'getProtectionStatus':
          return 'disconnected';
        default:
          return null;
      }
    });

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(eventChannel, (MethodCall call) async => null);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(methodChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(eventChannel, null);
  });

  testWidgets('Dashboard renders and toggles Start/Stop Protection', (tester) async {
    await tester.pumpWidget(const AdShieldApp());

    expect(find.text('Home Dashboard'), findsOneWidget);
    expect(find.text('Protection Off'), findsOneWidget);
    expect(find.text('Start Protection'), findsOneWidget);
    expect(find.text('Free Plan'), findsOneWidget);

    await tester.tap(find.text('Start Protection'));
    await tester.pumpAndSettle();

    expect(find.text('Protection Active'), findsOneWidget);
    expect(find.text('Stop Protection'), findsOneWidget);

    await tester.tap(find.text('Stop Protection'));
    await tester.pumpAndSettle();

    expect(find.text('Protection Off'), findsOneWidget);
    expect(find.text('Start Protection'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Unavailable'), 200);
    expect(find.text('Unavailable'), findsOneWidget);
  });

  testWidgets('Dashboard updates on VPN counters, usage, entitlement, error and retry',
      (tester) async {
    final storage = InMemoryTokenStorage();
    final vpn = _StreamVpnService();
    var failUsage = true;

    final mockHttp = MockClient((req) async {
      final path = req.url.path;
      if (path.endsWith('/auth/login')) {
        return http.Response(
          jsonEncode({
            'user': {'id': 'u1', 'email': 'a@b.com', 'display_name': '', 'email_verified': true},
            'accessToken': 'acc',
            'refreshToken': 'ref',
          }),
          200,
        );
      }
      if (path.endsWith('/settings')) {
        return http.Response(jsonEncode({'settings': null}), 200);
      }
      if (path.endsWith('/usage/today')) {
        if (failUsage) {
          failUsage = false;
          throw const SocketException('offline');
        }
        return http.Response(
          jsonEncode({
            'used': 100,
            'limit': 100,
            'remaining': 0,
            'basicProtectionActive': true,
          }),
          200,
        );
      }
      return http.Response('{}', 200);
    });

    final state = AppState(
      vpnService: vpn,
      tokenStorage: storage,
      apiClient: ApiClient(
        tokenStorage: storage,
        httpClient: mockHttp,
        baseUrl: 'https://api.test/api/v1',
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: state,
            builder: (context, _) => DashboardScreen(appState: state),
          ),
        ),
      ),
    );

    // Empty / unauthenticated state
    expect(find.text('Not signed in'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);

    // Emit native VPN counters
    vpn.controller.add(const VpnStatsEvent(status: 'connected', queries: 17, blocked: 4));
    await tester.pump();
    expect(find.text('Protection Active'), findsOneWidget);
    expect(find.text('17'), findsOneWidget);
    expect(find.text('4 blocked locally'), findsOneWidget);

    // Login and trigger offline error -> Retry
    await state.login(email: 'a@b.com', password: 'Password123!');
    await state.loadUsage();
    await tester.pump();
    expect(find.text('No internet connection.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('100 / 100 ops'), findsOneWidget);
    expect(find.text('0 remaining'), findsOneWidget);

    await vpn.controller.close();
  });

  testWidgets('StatisticsScreen renders unauthenticated empty state', (tester) async {
    final state = AppState(vpnService: _StreamVpnService());
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: StatisticsScreen(appState: state)),
      ),
    );

    expect(find.text('DNS Queries Processed'), findsOneWidget);
    expect(find.text('Sign in to sync your daily advanced-filtering allowance.'), findsOneWidget);
  });
}
