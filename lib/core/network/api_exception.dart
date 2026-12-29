import 'dart:convert';

import 'package:dio/dio.dart';

/// Why a request failed, in the terms the rest of the app decides on.
class ApiException implements Exception {
  const ApiException({
    required this.code,
    required this.message,
    this.statusCode,
    this.retryAfter,
  });

  /// Reads the API's `{"error": {code, message, details}}` envelope.
  factory ApiException.fromResponse(int statusCode, Object? body) {
    final envelope = body is Map<String, dynamic> ? body['error'] : null;
    if (envelope is! Map<String, dynamic>) {
      return ApiException(
        code: 'HTTP_$statusCode',
        message: 'The server returned an unexpected response ($statusCode).',
        statusCode: statusCode,
      );
    }
    final details = envelope['details'];
    final retryAfter = details is Map<String, dynamic>
        ? details['retry_after_seconds']
        : null;
    return ApiException(
      code: envelope['code'] as String? ?? 'HTTP_$statusCode',
      message: _firstFieldMessage(details) ?? envelope['message'] as String,
      statusCode: statusCode,
      retryAfter: retryAfter is int ? Duration(seconds: retryAfter) : null,
    );
  }

  static const network = ApiException(
    code: 'NETWORK_UNAVAILABLE',
    message: 'No connection to the server.',
  );

  static const sessionExpired = ApiException(
    code: 'SESSION_EXPIRED',
    message: 'Your session has ended. Sign in again.',
    statusCode: 401,
  );

  final String code;
  final String message;

  /// Null when no response arrived.
  final int? statusCode;
  final Duration? retryAfter;

  bool get isNetwork => statusCode == null;

  /// Sending the same request again later can succeed.
  bool get isTransient =>
      isNetwork || statusCode == 408 || statusCode == 429 || statusCode! >= 500;

  static String? _firstFieldMessage(Object? details) {
    final fields = details is Map<String, dynamic> ? details['fields'] : null;
    if (fields is! List<dynamic> || fields.isEmpty) return null;
    final first = fields.first;
    if (first is! Map<String, dynamic>) return null;
    final field = (first['loc'] as String).split('.').last;
    return '$field: ${first['message']}';
  }

  @override
  String toString() => 'ApiException($code, $statusCode): $message';
}

/// Runs [request] and turns every Dio failure into an [ApiException].
///
/// A cancelled request stays a [DioException], because the caller asked for it.
Future<T> mapApiErrors<T>(Future<T> Function() request) async {
  try {
    return await request();
  } on DioException catch (error) {
    if (error.type == DioExceptionType.cancel) rethrow;
    throw await toApiException(error);
  }
}

Future<ApiException> toApiException(DioException error) async {
  final cause = error.error;
  if (cause is ApiException) return cause;
  final response = error.response;
  final statusCode = response?.statusCode;
  if (response == null || statusCode == null) return ApiException.network;
  return ApiException.fromResponse(statusCode, await _decode(response.data));
}

/// Streamed requests also deliver their error body as a stream.
Future<Object?> _decode(Object? data) async {
  if (data is! ResponseBody) return data;
  try {
    return jsonDecode(await utf8.decodeStream(data.stream));
  } on FormatException {
    return null;
  }
}
