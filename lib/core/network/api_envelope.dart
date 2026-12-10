/// Standard response envelope returned by the `ocop-trust` backend:
/// `{ "success": true, "data": ..., "meta": ... }`.
class ApiEnvelope<T> {
  const ApiEnvelope({
    required this.success,
    required this.data,
    this.message,
    this.meta,
  });

  final bool success;
  final T data;
  final String? message;
  final Map<String, dynamic>? meta;

  factory ApiEnvelope.fromJson(
    Map<String, dynamic> json,
    T Function(Object? rawData) parser,
  ) {
    return ApiEnvelope<T>(
      success: json['success'] as bool? ?? true,
      data: parser(json['data']),
      message: json['message']?.toString(),
      meta: json['meta'] is Map<String, dynamic>
          ? json['meta'] as Map<String, dynamic>
          : null,
    );
  }
}
