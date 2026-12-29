import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../../core/database/app_database.dart';
import '../../../core/network/api_exception.dart';
import '../../auth/data/session_store.dart';
import '../data/shipment_api.dart';
import '../domain/shipment.dart';
import 'shipment_store.dart';

enum SyncPhase { idle, syncing, offline, failed }

class SyncStatus {
  const SyncStatus(this.phase, {this.lastSyncedAt, this.message});

  final SyncPhase phase;
  final DateTime? lastSyncedAt;
  final String? message;
}

/// Sends queued changes, then downloads the server's state. Always in that
/// order and never twice at once, so a download cannot overwrite a change that
/// is being sent.
class SyncEngine {
  SyncEngine({
    required this._api,
    required this._store,
    required this._sessions,
    this._firstRetry = const Duration(seconds: 5),
  });

  static const _longestRetry = Duration(minutes: 5);

  final ShipmentApi _api;
  final ShipmentStore _store;
  final SessionStore _sessions;
  final Duration _firstRetry;

  final ValueNotifier<SyncStatus> _status = ValueNotifier(
    const SyncStatus(SyncPhase.idle),
  );
  Future<void>? _running;
  bool _runAgain = false;
  Timer? _retryTimer;
  int _failures = 0;
  bool _disposed = false;

  ValueListenable<SyncStatus> get status => _status;

  /// Runs a sync, or joins the current one and has it go round once more so
  /// that a change queued in the meantime is not left behind.
  Future<void> sync() {
    if (_running != null) {
      _runAgain = true;
      return _running!;
    }
    return _running = _loop().whenComplete(() => _running = null);
  }

  /// Forgets the previous user's progress.
  void reset() {
    _retryTimer?.cancel();
    _failures = 0;
    _setStatus(const SyncStatus(SyncPhase.idle));
  }

  void dispose() {
    _disposed = true;
    _retryTimer?.cancel();
    _status.dispose();
  }

  Future<void> _loop() async {
    do {
      _runAgain = false;
      final ownerId = _sessions.current?.user.id;
      if (ownerId == null) return;
      _retryTimer?.cancel();
      _setStatus(
        SyncStatus(SyncPhase.syncing, lastSyncedAt: _status.value.lastSyncedAt),
      );
      try {
        final serverError = await _sendQueue(ownerId);
        final shipments = await _api.fetchRecent();
        if (!_isCurrent(ownerId)) return;
        await _store.replaceAll(ownerId, shipments);
        if (serverError != null) throw serverError;
        _failures = 0;
        _setStatus(SyncStatus(SyncPhase.idle, lastSyncedAt: DateTime.now()));
      } on ApiException catch (error) {
        if (!_isCurrent(ownerId)) return;
        _setStatus(
          SyncStatus(
            error.isNetwork ? SyncPhase.offline : SyncPhase.failed,
            lastSyncedAt: _status.value.lastSyncedAt,
            message: error.message,
          ),
        );
        if (error.isTransient) _scheduleRetry(error.retryAfter);
        // Going round again now would only fail the same way.
        return;
      }
    } while (_runAgain && !_disposed);
  }

  /// Replays the queue in order. Returns a server error that kept a change
  /// waiting, and throws when no request can succeed at the moment.
  Future<ApiException?> _sendQueue(String ownerId) async {
    // One shipment's trouble must not hold up the others.
    final blocked = <String>{};
    ApiException? serverError;

    while (_isCurrent(ownerId)) {
      final operation = await _nextOperation(ownerId, blocked);
      if (operation == null) break;
      await _store.recordAttempt(operation);
      try {
        await _store.settle(operation, await _send(operation));
      } on ApiException catch (error) {
        if (error.statusCode == 401) rethrow;
        if (!error.isTransient) {
          await _store.reject(operation.id, error.message);
        } else if (error.isNetwork || error.statusCode == 429) {
          rethrow;
        } else {
          serverError = error;
        }
        blocked.add(operation.shipmentId);
      }
    }
    return serverError;
  }

  Future<PendingOperation?> _nextOperation(
    String ownerId,
    Set<String> blocked,
  ) async {
    for (final operation in await _store.operations(ownerId)) {
      if (operation.state == OperationState.rejected) {
        blocked.add(operation.shipmentId);
      }
      if (!blocked.contains(operation.shipmentId)) return operation;
    }
    return null;
  }

  Future<Shipment> _send(PendingOperation operation) async {
    final payload = jsonDecode(operation.payload) as Map<String, dynamic>;
    switch (operation.type) {
      case OperationType.create:
        return _api.create(
          ShipmentDraft.fromJson(payload),
          idempotencyKey: operation.idempotencyKey!,
        );
      case OperationType.transition:
        final request = TransitionRequest.fromJson(payload);
        if (operation.attempts > 0) {
          final server = await _api.fetch(operation.shipmentId);
          if (_wasApplied(server, operation, request)) return server;
        }
        return _api.transition(operation.shipmentId, request);
    }
  }

  /// Whether an earlier attempt went through although its response was lost.
  ///
  /// Every change adds one event and one version, so the events past the base
  /// version are exactly those that happened after this change was made.
  bool _wasApplied(
    Shipment server,
    PendingOperation operation,
    TransitionRequest request,
  ) => server.events
      .skip(operation.baseVersion!)
      .any(
        (event) =>
            event.actorId == operation.ownerId &&
            event.newStatus == request.status,
      );

  void _scheduleRetry(Duration? serverDelay) {
    final backoff = _firstRetry * pow(2, min(_failures++, 10)).toInt();
    final delay =
        serverDelay ?? (backoff > _longestRetry ? _longestRetry : backoff);
    _retryTimer?.cancel();
    if (!_disposed) _retryTimer = Timer(delay, () => unawaited(sync()));
  }

  bool _isCurrent(String ownerId) =>
      !_disposed && _sessions.current?.user.id == ownerId;

  void _setStatus(SyncStatus status) {
    if (!_disposed) _status.value = status;
  }
}
