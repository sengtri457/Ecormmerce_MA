class SuccessResponse<T> {
  final int statusCode;
  final String message;
  final DateTime? timestamp;
  final T payload;

  const SuccessResponse({
    required this.statusCode,
    required this.message,
    this.timestamp,
    required this.payload,
  });

  factory SuccessResponse.fromJson(
    Map<String, dynamic> json,
    T Function(dynamic raw) fromPayload,
  ) {
    return SuccessResponse<T>(
      statusCode: (json['statusCode'] as num?)?.toInt() ?? 200,
      message: json['message'] as String? ?? '',
      timestamp: json['timestamp'] != null
          ? DateTime.tryParse(json['timestamp'].toString())
          : null,
      payload: fromPayload(json['payload']),
    );
  }
}

class PaginationResponse<T> {
  final int statusCode;
  final String message;

  /// 1-based page index returned by Spring Boot `ApiResponseUtil.pagination`.
  final int page;
  final int size;
  final int totalElements;
  final int totalPages;
  final bool first;
  final bool last;
  final bool empty;
  final bool hasNext;
  final bool hasPrevious;
  final DateTime? timestamp;
  final List<T> payload;

  const PaginationResponse({
    required this.statusCode,
    required this.message,
    required this.page,
    required this.size,
    required this.totalElements,
    required this.totalPages,
    required this.first,
    required this.last,
    required this.empty,
    required this.hasNext,
    required this.hasPrevious,
    this.timestamp,
    required this.payload,
  });

  factory PaginationResponse.fromJson(
    Map<String, dynamic> json,
    T Function(dynamic item) fromItem,
  ) {
    final rawList = json['payload'] as List? ?? const [];
    return PaginationResponse<T>(
      statusCode: (json['statusCode'] as num?)?.toInt() ?? 200,
      message: json['message'] as String? ?? '',
      page: (json['page'] as num?)?.toInt() ?? 1,
      size: (json['size'] as num?)?.toInt() ?? rawList.length,
      totalElements: (json['totalElements'] as num?)?.toInt() ?? rawList.length,
      totalPages: (json['totalPages'] as num?)?.toInt() ?? 1,
      first: json['first'] as bool? ?? true,
      last: json['last'] as bool? ?? true,
      empty: json['empty'] as bool? ?? rawList.isEmpty,
      hasNext: json['hasNext'] as bool? ?? false,
      hasPrevious: json['hasPrevious'] as bool? ?? false,
      timestamp: json['timestamp'] != null
          ? DateTime.tryParse(json['timestamp'].toString())
          : null,
      payload: rawList.map(fromItem).toList(),
    );
  }
}

class ApiException implements Exception {
  static const String connectionMessage =
      'Unable to reach the server. Check your internet connection and try again.';

  final int statusCode;
  final String errorCode;
  final String message;
  final Map<String, String> fieldErrors;
  final String? path;

  const ApiException({
    required this.statusCode,
    required this.errorCode,
    required this.message,
    this.fieldErrors = const {},
    this.path,
  });

  bool get isValidationError => statusCode == 400;
  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  bool get isNotFound => statusCode == 404;
  bool get isConflict => statusCode == 409;
  bool get isRateLimited => statusCode == 429;
  bool get isNetworkError => statusCode == 0;

  String get displayMessage {
    for (final value in fieldErrors.values) {
      final trimmed = value.trim();
      if (trimmed.isNotEmpty) return trimmed;
    }
    final trimmedMsg = message.trim();
    return trimmedMsg.isNotEmpty ? trimmedMsg : 'Request failed ($statusCode)';
  }

  factory ApiException.fromJson(
    Map<String, dynamic> json, {
    int? fallbackStatusCode,
  }) {
    final rawDetails = json['details'];
    final parsedDetails = <String, String>{};
    if (rawDetails is Map) {
      for (final entry in rawDetails.entries) {
        parsedDetails[entry.key.toString()] = entry.value?.toString() ?? '';
      }
    }
    return ApiException(
      statusCode: (json['statusCode'] as num?)?.toInt() ?? fallbackStatusCode ?? 500,
      errorCode: json['error'] as String? ?? 'API_ERROR',
      message: json['message'] as String? ?? 'An unexpected error occurred.',
      fieldErrors: parsedDetails,
      path: json['path'] as String?,
    );
  }

  @override
  String toString() =>
      'ApiException(statusCode: $statusCode, errorCode: $errorCode, message: $message)';
}
