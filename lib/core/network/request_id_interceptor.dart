import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

/// Adds the `X-Request-ID` the API writes to its logs. A retry keeps its ID, so
/// both attempts can be found together.
class RequestIdInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.headers.putIfAbsent('X-Request-ID', () => const Uuid().v4());
    handler.next(options);
  }
}
