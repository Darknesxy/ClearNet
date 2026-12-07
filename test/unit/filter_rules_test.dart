import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:adshield/services/api/api_client.dart';
import 'package:adshield/services/api/filter_api_service.dart';
import 'package:adshield/services/protection/vpn_service.dart';
import 'package:adshield/state/app_state.dart';
import 'api_client_test.dart';

class FakeVpnService extends VpnService {
  List<String> lastAllowlist = [];
  List<String> lastBlocklist = [];
  int updateCount = 0;

  @override
  Stream<VpnStatsEvent> get events => const Stream.empty();

  @override
  Future<bool> updateFilterRules({
    required List<String> allowlist,
    required List<String> blocklist,
  }) async {
    lastAllowlist = allowlist;
    lastBlocklist = blocklist;
    updateCount++;
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('FilterApiService.normalizeDomain validates and normalizes domains', () {
    expect(FilterApiService.normalizeDomain('  Ads.Example.COM. '), 'ads.example.com');
    expect(FilterApiService.normalizeDomain('invalid domain'), isNull);
    expect(FilterApiService.normalizeDomain('localhost'), isNull);
  });

  test('AppState loads filters, gates premium, and syncs custom rules to VpnService', () async {
    final storage = InMemoryTokenStorage();
    final fakeVpn = FakeVpnService();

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
      if (path.endsWith('/filters')) {
        return http.Response(
          jsonEncode({
            'filterLists': [
              {
                'id': 'basic',
                'name': 'Basic Ads',
                'category': 'ads',
                'version': '1.0.0',
                'sha256_checksum': 'abc123',
                'domain_count': 24,
                'is_premium': false,
                'accessible': true,
              },
              {
                'id': 'pro',
                'name': 'Privacy Pro',
                'category': 'trackers',
                'version': '1.0.0',
                'sha256_checksum': 'def456',
                'domain_count': 100,
                'is_premium': true,
                'accessible': false,
              },
            ],
          }),
          200,
        );
      }
      if (path.endsWith('/rules') && req.method == 'GET') {
        return http.Response(jsonEncode({'rules': []}), 200);
      }
      if (path.endsWith('/rules') && req.method == 'POST') {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'rule': {
              'id': 'r1',
              'domain': body['domain'],
              'rule_type': body['ruleType'],
            },
          }),
          201,
        );
      }
      if (path.endsWith('/rules/r1') && req.method == 'DELETE') {
        return http.Response(jsonEncode({'deleted': true}), 200);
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

    await state.login(email: 'a@b.com', password: 'Password123!');
    await state.loadFiltersAndRules();

    expect(state.filterLists.length, 2);
    expect(state.filterLists[0].accessible, isTrue);
    expect(state.filterLists[1].accessible, isFalse);

    final invalid = await state.addCustomRule(rawDomain: 'bad domain', ruleType: 'block');
    expect(invalid, isFalse);
    expect(state.filtersError, 'Invalid domain name');

    final added = await state.addCustomRule(rawDomain: 'TRACKER.TEST', ruleType: 'block');
    expect(added, isTrue);
    expect(fakeVpn.lastBlocklist, ['tracker.test']);

    final deleted = await state.deleteCustomRule('r1');
    expect(deleted, isTrue);
    expect(fakeVpn.lastBlocklist, isEmpty);
  });
}
