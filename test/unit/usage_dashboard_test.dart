import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:adshield/services/api/api_client.dart';
import 'package:adshield/services/protection/vpn_service.dart';
import 'package:adshield/state/app_state.dart';
import 'api_client_test.dart';

class StreamingFakeVpnService extends VpnService {
  final StreamController<VpnStatsEvent> controller =
      StreamController<VpnStatsEvent>.broadcast();

  @override
  Stream<VpnStatsEvent> get events => controller.stream;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('AppState updates native DNS counters and handles exhausted free quota', () async {
    final storage = InMemoryTokenStorage();
    final fakeVpn = StreamingFakeVpnService();
    var failUsageOnce = true;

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
        if (failUsageOnce) {
          failUsageOnce = false;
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

    final client = ApiClient(
      tokenStorage: storage,
      httpClient: mockHttp,
      baseUrl: 'https://api.test/api/v1',
    );
    final state = AppState(
      vpnService: fakeVpn,
      tokenStorage: storage,
      apiClient: client,
    );

    // Emit native VPN counters
    fakeVpn.controller.add(
      const VpnStatsEvent(status: 'connected', queries: 42, blocked: 9),
    );
    await Future<void>.delayed(Duration.zero);
    expect(state.isProtected, isTrue);
    expect(state.dnsQueries, 42);
    expect(state.blockedQueries, 9);

    await state.login(email: 'a@b.com', password: 'Password123!');

    // First loadUsage fails with offline error
    await state.loadUsage();
    expect(state.usageError, 'No internet connection.');

    // Retry succeeds with exhausted free quota, but basicProtectionActive remains true
    await state.loadUsage();
    expect(state.usageError, isNull);
    expect(state.usage.used, 100);
    expect(state.usage.remaining, 0);
    expect(state.usage.basicProtectionActive, isTrue);

    await fakeVpn.controller.close();
  });
}
