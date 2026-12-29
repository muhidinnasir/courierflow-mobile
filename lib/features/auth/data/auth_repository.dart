import 'package:dio/dio.dart';

import '../../../core/network/api_exception.dart';
import '../domain/session.dart';
import '../domain/user.dart';
import 'session_store.dart';

class AuthRepository {
  AuthRepository({required this._publicDio, required this._sessions});

  final Dio _publicDio;
  final SessionStore _sessions;

  Future<Session> signIn({required String email, required String password}) =>
      _start('/auth/login', {'email': email.trim(), 'password': password});

  Future<Session> register({
    required String email,
    required String fullName,
    required String password,
    required UserRole role,
  }) => _start('/auth/register', {
    'email': email.trim(),
    'full_name': fullName.trim(),
    'password': password,
    'role': role.name,
  });

  /// Signs out on this device first, so it works without a connection. The
  /// server is then asked to revoke the refresh token.
  Future<void> signOut() async {
    final refreshToken = _sessions.current?.refreshToken;
    await _sessions.clear();
    if (refreshToken == null) return;
    try {
      await _publicDio.post<void>(
        '/auth/logout',
        data: {'refresh_token': refreshToken},
      );
    } on DioException {
      // Offline. The token is gone from this device and expires in 7 days.
    }
  }

  Future<Session> _start(String path, Map<String, dynamic> body) async {
    final response = await mapApiErrors(
      () => _publicDio.post<Map<String, dynamic>>(path, data: body),
    );
    final session = Session.fromJson(response.data!);
    await _sessions.save(session);
    return session;
  }
}
