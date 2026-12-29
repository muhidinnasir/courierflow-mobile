import 'dart:async';
import 'dart:convert';

import '../../../core/storage/secure_store.dart';
import '../domain/session.dart';

/// Holds the current session in memory and keeps the stored copy in step.
class SessionStore {
  SessionStore(this._store);

  static const _key = 'session';

  final SecureStore _store;
  final _changes = StreamController<Session?>.broadcast(sync: true);
  Session? _current;

  Session? get current => _current;

  /// Emits after every sign-in, token rotation, sign-out and expiry.
  Stream<Session?> get changes => _changes.stream;

  Future<Session?> restore() async {
    final stored = await _store.read(_key);
    if (stored == null) return null;
    try {
      _current = Session.fromJson(jsonDecode(stored) as Map<String, dynamic>);
    } on Object {
      // Unreadable after an app update: signing in again is the way out.
      await _store.delete(_key);
    }
    return _current;
  }

  /// Stores [session] before exposing it. If the app dies in between, the
  /// refresh token on disk is still the newest one the server issued.
  Future<void> save(Session session) async {
    await _store.write(_key, jsonEncode(session.toJson()));
    _current = session;
    _changes.add(session);
  }

  Future<void> clear() async {
    _current = null;
    _changes.add(null);
    await _store.delete(_key);
  }

  Future<void> dispose() => _changes.close();
}
