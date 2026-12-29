import 'package:dio/dio.dart';

import '../../../core/network/api_exception.dart';
import '../domain/session.dart';
import 'session_store.dart';

/// Rotates the token pair, once, however many requests need it.
///
/// The API revokes every token of a session when a refresh token is used twice
/// (ADR 0002 in courierflow-api). Two parallel refreshes would look exactly
/// like a stolen token and sign the user out, so all callers share one.
class TokenRefresher {
  TokenRefresher({required this._dio, required this._sessions});

  /// Must not carry the auth interceptor, or a rejected refresh would recurse.
  final Dio _dio;
  final SessionStore _sessions;
  Future<Session>? _inFlight;

  /// Returns a session newer than the one [rejectedToken] came from.
  ///
  /// Throws [ApiException.sessionExpired] when the server refuses the refresh
  /// token, and a network [ApiException] when it could not be asked. Only the
  /// first of those ends the session.
  Future<Session> refresh({required String rejectedToken}) {
    final current = _sessions.current;
    if (current == null) return Future.error(ApiException.sessionExpired);
    // A response can arrive after another request has already rotated the
    // pair. Its token is old, but the session is fine.
    if (current.accessToken != rejectedToken) return Future.value(current);
    return _inFlight ??= _rotate(current).whenComplete(() => _inFlight = null);
  }

  Future<Session> _rotate(Session current) async {
    final Session next;
    try {
      final response = await mapApiErrors(
        () => _dio.post<Map<String, dynamic>>(
          '/auth/refresh',
          data: {'refresh_token': current.refreshToken},
        ),
      );
      next = Session.fromJson(response.data!);
    } on ApiException catch (error) {
      if (error.isTransient) rethrow;
      if (_isStillCurrent(current)) await _sessions.clear();
      throw ApiException.sessionExpired;
    }

    if (!_isStillCurrent(current)) {
      // The user signed out while this was in flight. Saving the new pair
      // would sign them back in, so revoke it instead.
      await _revoke(next.refreshToken);
      throw ApiException.sessionExpired;
    }
    await _sessions.save(next);
    return next;
  }

  bool _isStillCurrent(Session session) =>
      _sessions.current?.refreshToken == session.refreshToken;

  Future<void> _revoke(String refreshToken) async {
    try {
      await _dio.post<void>(
        '/auth/logout',
        data: {'refresh_token': refreshToken},
      );
    } on DioException {
      // Best effort: the token was never stored and expires on its own.
    }
  }
}
