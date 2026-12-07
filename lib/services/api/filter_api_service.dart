import 'api_client.dart';

class FilterListItem {
  final String id;
  final String name;
  final String category;
  final String version;
  final String checksum;
  final int domainCount;
  final bool isPremium;
  final bool accessible;

  const FilterListItem({
    required this.id,
    required this.name,
    required this.category,
    required this.version,
    required this.checksum,
    required this.domainCount,
    required this.isPremium,
    required this.accessible,
  });

  factory FilterListItem.fromJson(Map<String, dynamic> json) {
    return FilterListItem(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      category: json['category'] as String? ?? '',
      version: json['version'] as String? ?? '1.0.0',
      checksum: json['sha256_checksum'] as String? ?? '',
      domainCount: (json['domain_count'] as num?)?.toInt() ?? 0,
      isPremium: json['is_premium'] as bool? ?? false,
      accessible: json['accessible'] as bool? ?? false,
    );
  }
}

class CustomRuleItem {
  final String id;
  final String domain;
  final String ruleType;

  const CustomRuleItem({
    required this.id,
    required this.domain,
    required this.ruleType,
  });

  factory CustomRuleItem.fromJson(Map<String, dynamic> json) {
    return CustomRuleItem(
      id: json['id'] as String? ?? '',
      domain: json['domain'] as String? ?? '',
      ruleType: json['rule_type'] as String? ?? 'block',
    );
  }
}

class FilterApiService {
  final ApiClient _client;

  FilterApiService({required ApiClient client}) : _client = client;

  static String? normalizeDomain(String raw) {
    final trimmed = raw.trim().toLowerCase().replaceAll(RegExp(r'\.+$'), '');
    if (trimmed.isEmpty || trimmed.length > 253) return null;
    final regex = RegExp(r'^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}$');
    return regex.hasMatch(trimmed) ? trimmed : null;
  }

  Future<List<FilterListItem>> getFilters() async {
    final res = await _client.get('/filters');
    final raw = res['filterLists'] as List<dynamic>? ?? [];
    return raw
        .map((e) => FilterListItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<List<CustomRuleItem>> getRules() async {
    final res = await _client.get('/rules');
    final raw = res['rules'] as List<dynamic>? ?? [];
    return raw
        .map((e) => CustomRuleItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<CustomRuleItem> addRule({
    required String domain,
    required String ruleType,
  }) async {
    final res = await _client.post(
      '/rules',
      body: {'domain': domain, 'ruleType': ruleType},
    );
    return CustomRuleItem.fromJson(Map<String, dynamic>.from(res['rule'] as Map));
  }

  Future<void> deleteRule(String id) async {
    await _client.delete('/rules/$id');
  }
}
