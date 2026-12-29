import 'package:dio/dio.dart';

import '../../features/auth/data/session_store.dart';
import '../../features/auth/data/token_refresher.dart';
import 'api_exception.dart';

/// Signs requests, and repeats one after a refresh when its token has expired.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required this._dio,
    required this._sessions,
    required this._refresher,
  });

  static const _sentToken = 'auth.sentToken';
  static const _retried = 'auth.retried';

  final Dio _dio;
  final SessionStore _sessions;
  final TokenRefresher _refresher;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final token = _sessions.current?.accessToken;
    if (token != null) {
      options.headers['Authorization'] = 'Bearer $token';
      options.extra[_sentToken] = token;
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final options = err.requestOptions;
    final sentToken = options.extra[_sentToken];
    if (err.response?.statusCode != 401 ||
        sentToken is! String ||
        options.extra[_retried] == true) {
      return handler.next(err);
    }

    try {
      await _refresher.refresh(rejectedToken: sentToken);
      options.extra[_retried] = true;
      handler.resolve(await _dio.fetch<dynamic>(options));
    } on ApiException catch (error) {
      handler.reject(err.copyWith(error: error));
    } on DioException catch (error) {
      handler.reject(error);
    }
  }
}
