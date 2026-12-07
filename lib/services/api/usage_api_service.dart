import 'api_client.dart';

class UsageTodayData {
  final int used;
  final int limit;
  final int remaining;
  final bool basicProtectionActive;

  const UsageTodayData({
    this.used = 0,
    this.limit = 100,
    this.remaining = 100,
    this.basicProtectionActive = true,
  });

  factory UsageTodayData.fromJson(Map<String, dynamic> json) {
    return UsageTodayData(
      used: (json['used'] as num?)?.toInt() ?? 0,
      limit: (json['limit'] as num?)?.toInt() ?? 100,
      remaining: (json['remaining'] as num?)?.toInt() ?? 100,
      basicProtectionActive: json['basicProtectionActive'] as bool? ?? true,
    );
  }
}

class UsageApiService {
  final ApiClient _client;

  UsageApiService({required ApiClient client}) : _client = client;

  Future<UsageTodayData> getTodayUsage() async {
    final res = await _client.get('/usage/today');
    return UsageTodayData.fromJson(res);
  }
}
