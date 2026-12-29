import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../auth/domain/user.dart';
import '../domain/shipment.dart';
import '../domain/shipment_view.dart';
import '../sync/shipment_store.dart';
import '../sync/sync_engine.dart';
import 'shipment_api.dart';

/// Shipments of one signed-in user. Every change is stored first and sent
/// second, so it behaves the same with and without a connection.
class ShipmentRepository {
  ShipmentRepository({
    required this._user,
    required this._store,
    required this._engine,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final User _user;
  final ShipmentStore _store;
  final SyncEngine _engine;
  final DateTime Function() _now;

  Stream<List<ShipmentView>> watchShipments() => _store.watch(_user.id);

  Stream<List<PendingOperation>> watchQueue() =>
      _store.watchOperations(_user.id);

  Future<void> sync() => _engine.sync();

  /// Queues a new shipment and returns its ID on this device.
  Future<String> create(ShipmentDraft draft) async {
    final id = 'local-${const Uuid().v4()}';
    await _store.enqueue(
      PendingOperationsCompanion.insert(
        ownerId: _user.id,
        shipmentId: id,
        type: OperationType.create,
        payload: jsonEncode(draft.toJson()),
        idempotencyKey: Value(const Uuid().v4()),
        createdAt: _now(),
      ),
    );
    unawaited(_engine.sync());
    return id;
  }

  Future<void> transition(Shipment shipment, TransitionRequest request) async {
    if (!shipment.status.actionsFor(_user.role).contains(request.status)) {
      throw StateError(
        '${_user.role.name} cannot move a shipment from '
        '${shipment.status.apiValue} to ${request.status.apiValue}',
      );
    }
    await _store.enqueue(
      PendingOperationsCompanion.insert(
        ownerId: _user.id,
        shipmentId: shipment.id,
        type: OperationType.transition,
        payload: jsonEncode(request.toJson()),
        baseVersion: Value(shipment.version),
        createdAt: _now(),
      ),
    );
    unawaited(_engine.sync());
  }

  Future<void> retryRejected(String shipmentId) async {
    await _store.retry(_user.id, shipmentId);
    unawaited(_engine.sync());
  }

  Future<void> discardRejected(String shipmentId) =>
      _store.discardRejected(_user.id, shipmentId);
}
