import 'package:drift/drift.dart';

part 'app_database.g.dart';

/// The last state the server confirmed for each shipment.
///
/// Changes made on this device are not written here. They live in
/// [PendingOperations] and are laid over these rows when shipments are read,
/// so dropping a rejected change needs no rollback.
class CachedShipments extends Table {
  TextColumn get id => text()();
  TextColumn get ownerId => text()();

  /// The ID this shipment had while it existed only on this device. A screen
  /// opened before the sync keeps working after it.
  TextColumn get localId => text().nullable()();
  TextColumn get payload => text()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {ownerId, id};
}

enum OperationType { create, transition }

enum OperationState {
  /// Waiting to be sent.
  pending,

  /// Refused by the server. The user decides whether to retry or discard.
  rejected,
}

/// Changes waiting for the server, replayed in the order they were made.
class PendingOperations extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get ownerId => text()();
  TextColumn get shipmentId => text()();
  TextColumn get type => textEnum<OperationType>()();
  TextColumn get payload => text()();

  /// Sent with every attempt of a create, so the API never registers it twice.
  TextColumn get idempotencyKey => text().nullable()();

  /// Shipment version a transition was made against. The API has no
  /// idempotency key for transitions, so this shows whether an attempt with a
  /// lost response was applied.
  IntColumn get baseVersion => integer().nullable()();
  TextColumn get state => textEnum<OperationState>().withDefault(
    Constant(OperationState.pending.name),
  )();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
}

@DriftDatabase(tables: [CachedShipments, PendingOperations])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  @override
  int get schemaVersion => 1;

  @override
  DriftDatabaseOptions get options =>
      const DriftDatabaseOptions(storeDateTimeAsText: true);

  /// Removes everything one user left on this device.
  Future<void> deleteOwner(String ownerId) => transaction(() async {
    await (delete(
      cachedShipments,
    )..where((row) => row.ownerId.equals(ownerId))).go();
    await (delete(
      pendingOperations,
    )..where((row) => row.ownerId.equals(ownerId))).go();
  });
}
