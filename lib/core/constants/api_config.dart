class ApiConfig {
  /// Configurable via `--dart-define=API_BASE_URL=https://...`
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:3000/api/v1',
  );

  static const Duration requestTimeout = Duration(seconds: 15);
}
