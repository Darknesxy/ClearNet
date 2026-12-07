import 'api_client.dart';

class UserSettingsData {
  final String themeMode;
  final String dnsUpstream;
  final bool autoStart;

  const UserSettingsData({
    this.themeMode = 'dark',
    this.dnsUpstream = '1.1.1.1',
    this.autoStart = false,
  });

  factory UserSettingsData.fromJson(Map<String, dynamic> json) {
    return UserSettingsData(
      themeMode: json['theme_mode'] as String? ?? 'dark',
      dnsUpstream: json['dns_upstream'] as String? ?? '1.1.1.1',
      autoStart: json['auto_start'] as bool? ?? false,
    );
  }
}

class SettingsApiService {
  final ApiClient _client;

  SettingsApiService({required ApiClient client}) : _client = client;

  Future<UserSettingsData> getSettings() async {
    final res = await _client.get('/settings');
    final data = res['settings'] as Map<String, dynamic>?;
    return data != null ? UserSettingsData.fromJson(data) : const UserSettingsData();
  }

  Future<UserSettingsData> updateSettings({
    String? themeMode,
    String? dnsUpstream,
    bool? autoStart,
  }) async {
    final res = await _client.put(
      '/settings',
      body: {
        if (themeMode != null) 'themeMode': themeMode,
        if (dnsUpstream != null) 'dnsUpstream': dnsUpstream,
        if (autoStart != null) 'autoStart': autoStart,
      },
    );
    final data = res['settings'] as Map<String, dynamic>?;
    return data != null ? UserSettingsData.fromJson(data) : const UserSettingsData();
  }
}
