/// Pagination metadata returned by `TransformInterceptor` in `ocop-trust`.
class ApiPagination {
  const ApiPagination({
    required this.total,
    required this.currentPage,
    required this.totalPage,
    required this.perPage,
  });

  final int total;
  final int currentPage;
  final int totalPage;
  final int perPage;

  bool get hasNextPage => currentPage < totalPage;

  factory ApiPagination.fromJson(Map<String, dynamic> json) {
    return ApiPagination(
      total: (json['total'] as num?)?.toInt() ?? 0,
      currentPage: (json['currentPage'] as num?)?.toInt() ??
          (json['page'] as num?)?.toInt() ??
          1,
      totalPage: (json['totalPage'] as num?)?.toInt() ?? 1,
      perPage: (json['perPage'] as num?)?.toInt() ??
          (json['limit'] as num?)?.toInt() ??
          20,
    );
  }
}

/// Standard response envelope returned by the `ocop-trust` backend:
/// `{ "statusCode": 200, "message": "...", "data": ..., "pagination": ... }`.
class ApiEnvelope<T> {
  const ApiEnvelope({
    required this.success,
    required this.data,
    this.statusCode,
    this.message,
    this.meta,
    this.pagination,
  });

  final bool success;
  final T data;
  final int? statusCode;
  final String? message;
  final Map<String, dynamic>? meta;
  final ApiPagination? pagination;

  factory ApiEnvelope.fromJson(
    Map<String, dynamic> json,
    T Function(Object? rawData) parser,
  ) {
    final rawPagination = json['pagination'] ?? json['meta'];
    return ApiEnvelope<T>(
      success: json['success'] as bool? ?? true,
      statusCode: (json['statusCode'] as num?)?.toInt(),
      data: parser(json['data']),
      message: json['message']?.toString(),
      meta: json['meta'] is Map<String, dynamic>
          ? json['meta'] as Map<String, dynamic>
          : null,
      pagination: rawPagination is Map<String, dynamic>
          ? ApiPagination.fromJson(rawPagination)
          : null,
    );
  }
}
