enum ApiErrorType { network, timeout, unauthorized, server, unknown }

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final ApiErrorType type;

  const ApiException({
    required this.message,
    required this.type,
    this.statusCode,
  });

  @override
  String toString() => 'ApiException($type, $statusCode): $message';
}
