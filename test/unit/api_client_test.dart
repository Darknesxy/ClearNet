import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:adshield/services/api/api_client.dart';
import 'package:adshield/services/api/api_exception.dart';
import 'package:adshield/services/api/token_storage.dart';

class InMemoryTokenStorage extends TokenStorage {
  final Map<String, String> _mem = {};

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
    String? userId,
  }) async {
    _mem['access'] = accessToken;
    _mem['refresh'] = refreshToken;
    if (userId != null) _mem['userId'] = userId;
  }

  @override
  Future<String?> getAccessToken() async => _mem['access'];

  @override
  Future<String?> getRefreshToken() async => _mem['refresh'];

  @override
  Future<String?> getUserId() async => _mem['userId'];

  @override
  Future<void> clearAll() async => _mem.clear();
}

void main() {
  group('TokenStorage', () {
    test('saves, reads, and clears tokens', () async {
      final storage = InMemoryTokenStorage();
      await storage.saveTokens(
        accessToken: 'acc_1',
        refreshToken: 'ref_1',
        userId: 'usr_1',
      );
      expect(await storage.getAccessToken(), 'acc_1');
      expect(await storage.getRefreshToken(), 'ref_1');
      expect(await storage.getUserId(), 'usr_1');

      await storage.clearAll();
      expect(await storage.getAccessToken(), isNull);
      expect(await storage.getRefreshToken(), isNull);
      expect(await storage.getUserId(), isNull);
    });
  });

  group('ApiClient', () {
    test('refreshes token on 401 and retries original request once', () async {
      final storage = InMemoryTokenStorage();
      await storage.saveTokens(accessToken: 'expired', refreshToken: 'ref_1');

      var meCalls = 0;
      final mockHttp = MockClient((req) async {
        if (req.url.path.endsWith('/auth/refresh')) {
          return http.Response(
            jsonEncode({'accessToken': 'fresh', 'refreshToken': 'ref_2'}),
            200,
          );
        }
        meCalls++;
        if (req.headers['Authorization'] == 'Bearer expired') {
          return http.Response(jsonEncode({'error': 'expired'}), 401);
        }
        return http.Response(jsonEncode({'user': {'email': 'a@b.com'}}), 200);
      });

      final client = ApiClient(
        tokenStorage: storage,
        httpClient: mockHttp,
        baseUrl: 'https://api.test/api/v1',
      );

      final res = await client.get('/auth/me');
      expect(meCalls, 2);
      expect(res['user']['email'], 'a@b.com');
      expect(await storage.getAccessToken(), 'fresh');
      expect(await storage.getRefreshToken(), 'ref_2');
    });

    test('concurrent 401 requests share a single refresh call', () async {
      final storage = InMemoryTokenStorage();
      await storage.saveTokens(accessToken: 'expired', refreshToken: 'ref_1');

      var refreshCount = 0;
      final mockHttp = MockClient((req) async {
        if (req.url.path.endsWith('/auth/refresh')) {
          refreshCount++;
          await Future<void>.delayed(const Duration(milliseconds: 20));
          return http.Response(
            jsonEncode({'accessToken': 'fresh', 'refreshToken': 'ref_2'}),
            200,
          );
        }
        if (req.headers['Authorization'] == 'Bearer expired') {
          return http.Response(jsonEncode({'error': 'expired'}), 401);
        }
        return http.Response(jsonEncode({'ok': true}), 200);
      });

      final client = ApiClient(
        tokenStorage: storage,
        httpClient: mockHttp,
        baseUrl: 'https://api.test/api/v1',
      );

      final results = await Future.wait([
        client.get('/usage/today'),
        client.get('/filters'),
      ]);
      expect(refreshCount, 1);
      expect(results[0]['ok'], true);
      expect(results[1]['ok'], true);
    });

    test('clears tokens and calls onSessionExpired when refresh fails', () async {
      final storage = InMemoryTokenStorage();
      await storage.saveTokens(accessToken: 'expired', refreshToken: 'bad_ref');

      var expiredCalled = false;
      final mockHttp = MockClient((req) async {
        return http.Response(jsonEncode({'error': 'unauthorized'}), 401);
      });

      final client = ApiClient(
        tokenStorage: storage,
        httpClient: mockHttp,
        baseUrl: 'https://api.test/api/v1',
        onSessionExpired: () => expiredCalled = true,
      );

      await expectLater(
        client.get('/auth/me'),
        throwsA(isA<ApiException>().having((e) => e.type, 'type', ApiErrorType.unauthorized)),
      );
      expect(expiredCalled, isTrue);
      expect(await storage.getAccessToken(), isNull);
      expect(await storage.getRefreshToken(), isNull);
    });

    test('maps SocketException and TimeoutException to ApiException', () async {
      final storage = InMemoryTokenStorage();
      final netClient = ApiClient(
        tokenStorage: storage,
        httpClient: MockClient((_) async => throw const SocketException('offline')),
        baseUrl: 'https://api.test/api/v1',
      );
      await expectLater(
        netClient.get('/health', auth: false),
        throwsA(isA<ApiException>().having((e) => e.type, 'type', ApiErrorType.network)),
      );

      final timeoutClient = ApiClient(
        tokenStorage: storage,
        httpClient: MockClient((_) async => throw TimeoutException('slow')),
        baseUrl: 'https://api.test/api/v1',
      );
      await expectLater(
        timeoutClient.get('/health', auth: false),
        throwsA(isA<ApiException>().having((e) => e.type, 'type', ApiErrorType.timeout)),
      );
    });
  });
}
