import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'mock_backend.dart';

/// Connects Dio to a [MockBackend] in place of a socket.
class MockHttpAdapter implements HttpClientAdapter {
  MockHttpAdapter(
    this.backend, {
    this.latency = Duration.zero,
    this.tokenDelay = Duration.zero,
  });

  final MockBackend backend;
  final Duration latency;

  /// Pause between streamed frames.
  final Duration tokenDelay;

  /// Fails every request before it reaches the backend.
  bool offline = false;

  /// Lets the backend handle a matching request, then loses the response. This
  /// is the case a client cannot tell apart from a request that never arrived.
  bool Function(RequestOptions options)? loseResponse;

  /// Answers a matching request with this status before the backend sees it.
  int? Function(RequestOptions options)? failWith;

  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final body = requestStream == null
        ? ''
        : await utf8.decodeStream(requestStream);
    await Future<void>.delayed(latency);
    if (offline) throw _connectionError(options);
    if (failWith?.call(options) case final statusCode?) {
      return ResponseBody.fromString('', statusCode);
    }

    final response = backend.handle(
      method: options.method,
      path: options.uri.path,
      query: options.uri.queryParameters,
      headers: {
        for (final MapEntry(:key, :value) in options.headers.entries)
          key.toLowerCase(): '$value',
      },
      body: body.isEmpty ? const {} : jsonDecode(body) as Map<String, dynamic>,
    );
    if (loseResponse?.call(options) ?? false) throw _connectionError(options);

    final headers = {
      Headers.contentTypeHeader: [Headers.jsonContentType],
      for (final MapEntry(:key, :value) in response.headers.entries)
        key: [value],
    };
    final frames = response.body;
    if (frames is List<String>) {
      return ResponseBody(
        _stream(frames),
        response.statusCode,
        headers: headers,
      );
    }
    return ResponseBody.fromString(
      frames == null ? '' : jsonEncode(frames),
      response.statusCode,
      headers: headers,
    );
  }

  Stream<Uint8List> _stream(List<String> frames) async* {
    for (final frame in frames) {
      await Future<void>.delayed(tokenDelay);
      if (offline) throw const HttpException('Connection lost');
      yield utf8.encode(frame);
    }
  }

  DioException _connectionError(RequestOptions options) =>
      DioException.connectionError(
        requestOptions: options,
        reason: 'The mock network is offline',
      );

  @override
  void close({bool force = false}) {}
}
