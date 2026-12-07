import '../../models/user_profile.dart';
import 'api_client.dart';
import 'token_storage.dart';

class AuthApiService {
  final ApiClient _client;
  final TokenStorage _tokenStorage;

  AuthApiService({
    required ApiClient client,
    required TokenStorage tokenStorage,
  })  : _client = client,
        _tokenStorage = tokenStorage;

  Future<UserProfile> register({
    required String email,
    required String password,
    String displayName = '',
  }) async {
    final res = await _client.post(
      '/auth/register',
      auth: false,
      body: {
        'email': email.trim(),
        'password': password,
        if (displayName.trim().isNotEmpty) 'displayName': displayName.trim(),
      },
    );
    final user = UserProfile.fromJson(res['user'] as Map<String, dynamic>);
    await _tokenStorage.saveTokens(
      accessToken: res['accessToken'] as String,
      refreshToken: res['refreshToken'] as String,
      userId: user.id,
    );
    return user;
  }

  Future<UserProfile> login({
    required String email,
    required String password,
  }) async {
    final res = await _client.post(
      '/auth/login',
      auth: false,
      body: {
        'email': email.trim(),
        'password': password,
      },
    );
    final user = UserProfile.fromJson(res['user'] as Map<String, dynamic>);
    await _tokenStorage.saveTokens(
      accessToken: res['accessToken'] as String,
      refreshToken: res['refreshToken'] as String,
      userId: user.id,
    );
    return user;
  }

  Future<UserProfile> fetchMe() async {
    final res = await _client.get('/auth/me');
    return UserProfile.fromJson(
      res['user'] as Map<String, dynamic>,
      entitlementJson: res['entitlement'] as Map<String, dynamic>?,
    );
  }

  Future<void> deleteAccount() async {
    await _client.delete('/auth/account');
    await _tokenStorage.clearAll();
  }

  Future<void> logout() => _tokenStorage.clearAll();
}
