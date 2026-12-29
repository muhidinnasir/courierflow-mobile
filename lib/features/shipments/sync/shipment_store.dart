import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../domain/shipment.dart';
import '../domain/shipment_view.dart';
import 'pending_overlay.dart';

/// Reads and writes the two offline tables for one user at a time.
class ShipmentStore {
  const ShipmentStore(this._database);

  final AppDatabase _database;

  /// Emits a consistent view of both tables after every change to either.
  Stream<List<ShipmentView>> watch(String ownerId) => _database
      .customSelect(
        'SELECT 1',
        readsFrom: {_database.cachedShipments, _database.pendingOperations},
      )
      .watch()
      .asyncMap((_) => read(ownerId));

  Future<List<ShipmentView>> read(String ownerId) => _database.transaction(
    () async => overlayPending(
      cached: await (_database.select(
        _database.cachedShipments,
      )..where((row) => row.ownerId.equals(ownerId))).get(),
      operations: await operations(ownerId),
    ),
  );

  /// The queue, oldest first.
  Future<List<PendingOperation>> operations(String ownerId) =>
      _operations(ownerId).get();

  Stream<List<PendingOperation>> watchOperations(String ownerId) =>
      _operations(ownerId).watch();

  Future<void> enqueue(PendingOperationsCompanion operation) =>
      _database.into(_database.pendingOperations).insert(operation);

  /// Written before a request leaves, so that even a crash halfway through is
  /// remembered as an attempt that may have reached the server.
  Future<void> recordAttempt(PendingOperation operation) => _update(
    operation.id,
    PendingOperationsCompanion(attempts: Value(operation.attempts + 1)),
  );

  Future<void> reject(int operationId, String reason) => _update(
    operationId,
    PendingOperationsCompanion(
      state: const Value(OperationState.rejected),
      lastError: Value(reason),
    ),
  );

  /// Puts every rejected change of a shipment back in the queue.
  Future<void> retry(String ownerId, String shipmentId) =>
      (_database.update(_database.pendingOperations)..where(
            (row) =>
                row.ownerId.equals(ownerId) & row.shipmentId.equals(shipmentId),
          ))
          .write(
            const PendingOperationsCompanion(
              state: Value(OperationState.pending),
              lastError: Value(null),
            ),
          );

  /// Drops the rejected change and everything queued after it for the same
  /// shipment, which was made on the assumption that it would go through.
  Future<void> discardRejected(String ownerId, String shipmentId) =>
      _database.transaction(() async {
        final queue = await operations(ownerId);
        final first = queue.indexWhere(
          (operation) =>
              operation.shipmentId == shipmentId &&
              operation.state == OperationState.rejected,
        );
        if (first == -1) return;
        final ids = [
          for (final operation in queue.skip(first))
            if (operation.shipmentId == shipmentId) operation.id,
        ];
        await (_database.delete(
          _database.pendingOperations,
        )..where((row) => row.id.isIn(ids))).go();
      });

  /// Stores the server's answer to [operation] and removes it from the queue.
  ///
  /// Later changes to the same shipment move to the server's ID and version.
  Future<void> settle(PendingOperation operation, Shipment server) =>
      _database.transaction(() async {
        await _put(
          operation.ownerId,
          server,
          localId: operation.type == OperationType.create
              ? Value(operation.shipmentId)
              : const Value.absent(),
        );
        await (_database.delete(
          _database.pendingOperations,
        )..where((row) => row.id.equals(operation.id))).go();

        var version = server.version;
        for (final later in await operations(operation.ownerId)) {
          if (later.shipmentId != operation.shipmentId) continue;
          await _update(
            later.id,
            PendingOperationsCompanion(
              shipmentId: Value(server.id),
              baseVersion: Value(version++),
            ),
          );
        }
      });

  /// Replaces the confirmed state with what the server returned. Shipments it
  /// no longer lists, such as one given to another courier, are removed.
  Future<void> replaceAll(String ownerId, List<Shipment> shipments) =>
      _database.transaction(() async {
        final ids = [for (final shipment in shipments) shipment.id];
        await (_database.delete(_database.cachedShipments)..where(
              (row) => row.ownerId.equals(ownerId) & row.id.isNotIn(ids),
            ))
            .go();
        for (final shipment in shipments) {
          await _put(ownerId, shipment);
        }
      });

  Future<void> deleteOwner(String ownerId) => _database.deleteOwner(ownerId);

  Future<void> _put(
    String ownerId,
    Shipment shipment, {
    Value<String?> localId = const Value.absent(),
  }) => _database
      .into(_database.cachedShipments)
      .insertOnConflictUpdate(
        CachedShipmentsCompanion(
          id: Value(shipment.id),
          ownerId: Value(ownerId),
          localId: localId,
          payload: Value(jsonEncode(shipment.toJson())),
          createdAt: Value(shipment.createdAt),
        ),
      );

  SimpleSelectStatement<$PendingOperationsTable, PendingOperation> _operations(
    String ownerId,
  ) => _database.select(_database.pendingOperations)
    ..where((row) => row.ownerId.equals(ownerId))
    ..orderBy([(row) => OrderingTerm.asc(row.id)]);

  Future<void> _update(int id, PendingOperationsCompanion values) =>
      (_database.update(
        _database.pendingOperations,
      )..where((row) => row.id.equals(id))).write(values);
}
