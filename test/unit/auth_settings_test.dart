import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:adshield/services/api/api_client.dart';
import 'package:adshield/state/app_state.dart';
import 'api_client_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Auth & Settings integration in AppState', () {
    test('login, settings sync, logout, and deleteAccount work end-to-end', () async {
      final storage = InMemoryTokenStorage();
      var savedDns = '1.1.1.1';
      var savedTheme = 'dark';

      final mockHttp = MockClient((req) async {
        final path = req.url.path;
        if (path.endsWith('/auth/login')) {
          return http.Response(
            jsonEncode({
              'user': {
                'id': 'u1',
                'email': 'user@clearnet.app',
                'display_name': 'Tester',
                'email_verified': true,
              },
              'accessToken': 'acc_1',
              'refreshToken': 'ref_1',
            }),
            200,
          );
        }
        if (path.endsWith('/settings') && req.method == 'GET') {
          return http.Response(
            jsonEncode({
              'settings': {
                'theme_mode': savedTheme,
                'dns_upstream': savedDns,
                'auto_start': true,
              },
            }),
            200,
          );
        }
        if (path.endsWith('/settings') && req.method == 'PUT') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          if (body['dnsUpstream'] != null) savedDns = body['dnsUpstream'] as String;
          if (body['themeMode'] != null) savedTheme = body['themeMode'] as String;
          return http.Response(
            jsonEncode({
              'settings': {
                'theme_mode': savedTheme,
                'dns_upstream': savedDns,
                'auto_start': true,
              },
            }),
            200,
          );
        }
        if (path.endsWith('/auth/account') && req.method == 'DELETE') {
          return http.Response(jsonEncode({'deleted': true}), 200);
        }
        return http.Response('{}', 200);
      });

      final client = ApiClient(
        tokenStorage: storage,
        httpClient: mockHttp,
        baseUrl: 'https://api.test/api/v1',
      );
      final state = AppState(tokenStorage: storage, apiClient: client);

      final ok = await state.login(email: 'user@clearnet.app', password: 'Password123!');
      expect(ok, isTrue);
      expect(state.isAuthenticated, isTrue);
      expect(state.currentUser?.email, 'user@clearnet.app');
      expect(state.autoStart, isTrue);

      await state.updateSettings(dnsUpstream: '9.9.9.9', themeMode: ThemeMode.light);
      expect(state.dnsUpstream, '9.9.9.9');
      expect(state.themeMode, ThemeMode.light);

      await state.logout();
      expect(state.isAuthenticated, isFalse);
      expect(await storage.getAccessToken(), isNull);
      expect(state.dnsUpstream, '1.1.1.1');

      await state.login(email: 'user@clearnet.app', password: 'Password123!');
      final deleted = await state.deleteAccount();
      expect(deleted, isTrue);
      expect(state.isAuthenticated, isFalse);
      expect(await storage.getRefreshToken(), isNull);
    });

    test('restoreSession loads user profile when refresh token exists', () async {
      final storage = InMemoryTokenStorage();
      await storage.saveTokens(accessToken: 'acc_1', refreshToken: 'ref_1', userId: 'u1');

      final mockHttp = MockClient((req) async {
        if (req.url.path.endsWith('/auth/me')) {
          return http.Response(
            jsonEncode({
              'user': {
                'id': 'u1',
                'email': 'restored@clearnet.app',
                'display_name': 'Restored',
                'email_verified': true,
              },
              'entitlement': {'plan_id': 'free', 'is_premium': false},
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/settings')) {
          return http.Response(
            jsonEncode({
              'settings': {'theme_mode': 'dark', 'dns_upstream': '8.8.8.8', 'auto_start': false}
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
      final state = AppState(tokenStorage: storage, apiClient: client);
      await state.restoreSession();

      expect(state.isAuthenticated, isTrue);
      expect(state.currentUser?.email, 'restored@clearnet.app');
      expect(state.dnsUpstream, '8.8.8.8');
    });
  });
}
