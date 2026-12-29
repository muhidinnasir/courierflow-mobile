import 'package:dio/dio.dart';

import '../../features/auth/data/session_store.dart';
import '../../features/auth/data/token_refresher.dart';
import 'auth_interceptor.dart';
import 'request_id_interceptor.dart';

/// The two HTTP clients of the app.
class ApiClients {
  ApiClients({
    required String baseUrl,
    required SessionStore sessions,
    HttpClientAdapter? adapter,
  }) : public = _client(baseUrl, adapter),
       authenticated = _client(baseUrl, adapter) {
    // The request ID is added first so that a retried request keeps it.
    public.interceptors.add(RequestIdInterceptor());
    authenticated.interceptors
      ..add(RequestIdInterceptor())
      ..add(
        AuthInterceptor(
          dio: authenticated,
          sessions: sessions,
          refresher: TokenRefresher(dio: public, sessions: sessions),
        ),
      );
  }

  /// For sign-in, refresh and public tracking. Never sends a token.
  final Dio public;

  /// For everything that needs a signed-in user.
  final Dio authenticated;

  static Dio _client(String baseUrl, HttpClientAdapter? adapter) {
    final dio = Dio(
      BaseOptions(
        baseUrl: '$baseUrl/api/v1',
        connectTimeout: const Duration(seconds: 10),
        sendTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 20),
        contentType: Headers.jsonContentType,
      ),
    );
    if (adapter != null) dio.httpClientAdapter = adapter;
    return dio;
  }

  void close() {
    public.close(force: true);
    authenticated.close(force: true);
  }
}
