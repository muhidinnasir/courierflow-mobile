import 'shipment.dart';

enum SyncState { synced, pending, rejected }

/// A shipment as this device should show it: what the server confirmed, plus
/// the changes that are still waiting here.
class ShipmentView {
  const ShipmentView({
    required this.shipment,
    this.localId,
    this.syncState = SyncState.synced,
    this.waitingChanges = 0,
    this.error,
  });

  final Shipment shipment;

  /// The ID the shipment had before the server registered it.
  final String? localId;
  final SyncState syncState;
  final int waitingChanges;

  /// Why the server refused a change, when [syncState] is rejected.
  final String? error;

  bool matches(String id) => shipment.id == id || localId == id;
}
