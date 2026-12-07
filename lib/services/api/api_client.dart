import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../../core/constants/api_config.dart';
import 'api_exception.dart';
import 'token_storage.dart';

class ApiClient {
  final http.Client _http;
  final TokenStorage _tokenStorage;
  final String baseUrl;
  final Duration timeout;
  final void Function()? onSessionExpired;

  Future<bool>? _refreshInFlight;

  ApiClient({
    required TokenStorage tokenStorage,
    http.Client? httpClient,
    this.baseUrl = ApiConfig.baseUrl,
    this.timeout = ApiConfig.requestTimeout,
    this.onSessionExpired,
  })  : _tokenStorage = tokenStorage,
        _http = httpClient ?? http.Client();

  Future<Map<String, dynamic>> get(String path, {bool auth = true}) =>
      _send('GET', path, auth: auth);

  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
    bool auth = true,
  }) =>
      _send('POST', path, body: body, auth: auth);

  Future<Map<String, dynamic>> put(
    String path, {
    Map<String, dynamic>? body,
    bool auth = true,
  }) =>
      _send('PUT', path, body: body, auth: auth);

  Future<Map<String, dynamic>> delete(String path, {bool auth = true}) =>
      _send('DELETE', path, auth: auth);

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool auth = true,
    bool retried = false,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final headers = <String, String>{'Content-Type': 'application/json'};

    if (auth) {
      final token = await _tokenStorage.getAccessToken();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }

    final http.Response response;
    try {
      final encoded = body != null ? jsonEncode(body) : null;
      switch (method) {
        case 'GET':
          response = await _http.get(uri, headers: headers).timeout(timeout);
        case 'POST':
          response = await _http
              .post(uri, headers: headers, body: encoded)
              .timeout(timeout);
        case 'PUT':
          response = await _http
              .put(uri, headers: headers, body: encoded)
              .timeout(timeout);
        case 'DELETE':
          response = await _http.delete(uri, headers: headers).timeout(timeout);
        default:
          throw ApiException(
            message: 'Unsupported HTTP method: $method',
            type: ApiErrorType.unknown,
          );
      }
    } on TimeoutException {
      throw const ApiException(
        message: 'Request timed out. Please try again.',
        type: ApiErrorType.timeout,
      );
    } on SocketException {
      throw const ApiException(
        message: 'No internet connection.',
        type: ApiErrorType.network,
      );
    } on http.ClientException catch (e) {
      throw ApiException(
        message: e.message,
        type: ApiErrorType.network,
      );
    }

    if (response.statusCode == 401 && auth && !retried) {
      final refreshed = await _refreshTokensSingleFlight();
      if (refreshed) {
        return _send(method, path, body: body, auth: auth, retried: true);
      }
      throw const ApiException(
        message: 'Session expired. Please log in again.',
        statusCode: 401,
        type: ApiErrorType.unauthorized,
      );
    }

    if (response.statusCode == 401) {
      throw const ApiException(
        message: 'Unauthorized request.',
        statusCode: 401,
        type: ApiErrorType.unauthorized,
      );
    }

    final decoded = response.body.isNotEmpty
        ? jsonDecode(response.body) as Map<String, dynamic>
        : <String, dynamic>{};

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return decoded;
    }

    throw ApiException(
      message: decoded['error'] as String? ?? 'Server error (${response.statusCode})',
      statusCode: response.statusCode,
      type: ApiErrorType.server,
    );
  }

  /// Ensures concurrent 401 responses share a single refresh call.
  Future<bool> _refreshTokensSingleFlight() {
    if (_refreshInFlight != null) return _refreshInFlight!;
    _refreshInFlight = _performRefresh().whenComplete(() {
      _refreshInFlight = null;
    });
    return _refreshInFlight!;
  }

  Future<bool> _performRefresh() async {
    final refreshToken = await _tokenStorage.getRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) {
      await _tokenStorage.clearAll();
      onSessionExpired?.call();
      return false;
    }

    try {
      final uri = Uri.parse('$baseUrl/auth/refresh');
      final response = await _http
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({'refreshToken': refreshToken}),
          )
          .timeout(timeout);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final newAccess = data['accessToken'] as String?;
        final newRefresh = data['refreshToken'] as String?;
        if (newAccess != null && newRefresh != null) {
          await _tokenStorage.saveTokens(
            accessToken: newAccess,
            refreshToken: newRefresh,
          );
          return true;
        }
      }
    } catch (_) {
      // Refresh failed; fall through to clear tokens
    }

    await _tokenStorage.clearAll();
    onSessionExpired?.call();
    return false;
  }
}
