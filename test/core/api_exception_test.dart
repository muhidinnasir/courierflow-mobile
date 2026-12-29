import 'dart:convert';
import 'dart:typed_data';

import 'package:courierflow_mobile/core/network/api_exception.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final options = RequestOptions(path: '/shipments');

  test('reads the API error envelope', () {
    final error = ApiException.fromResponse(429, {
      'error': {
        'code': 'RATE_LIMIT_EXCEEDED',
        'message': 'Too many tracking requests.',
        'details': {'retry_after_seconds': 12},
      },
    });
    expect(error.code, 'RATE_LIMIT_EXCEEDED');
    expect(error.retryAfter, const Duration(seconds: 12));
    expect(error.isTransient, isTrue);
  });

  test('names the field that failed validation', () {
    final error = ApiException.fromResponse(422, {
      'error': {
        'code': 'VALIDATION_ERROR',
        'message': 'Request validation failed.',
        'details': {
          'fields': [
            {'loc': 'body.recipient_phone', 'message': 'Too short'},
          ],
        },
      },
    });
    expect(error.message, 'recipient_phone: Too short');
    expect(error.isTransient, isFalse);
  });

  test('copes with a body that is not from the API', () {
    final error = ApiException.fromResponse(502, '<html></html>');
    expect(error.code, 'HTTP_502');
    expect(error.isTransient, isTrue);
  });

  test('decodes the error body of a streamed request', () async {
    final body = utf8.encode(
      '{"error": {"code": "FORBIDDEN", "message": "No access."}}',
    );
    final error = await toApiException(
      DioException(
        requestOptions: options,
        response: Response(
          requestOptions: options,
          statusCode: 403,
          data: ResponseBody(Stream.value(Uint8List.fromList(body)), 403),
        ),
      ),
    );
    expect(error.code, 'FORBIDDEN');
  });

  test('a missing response is a network failure', () async {
    final error = await toApiException(
      DioException.connectionError(requestOptions: options, reason: 'offline'),
    );
    expect(error.isNetwork, isTrue);
    expect(error.isTransient, isTrue);
  });
}
