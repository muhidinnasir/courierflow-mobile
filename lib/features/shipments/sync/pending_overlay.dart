import 'dart:convert';

import '../../../core/database/app_database.dart';
import '../data/shipment_api.dart';
import '../domain/shipment.dart';
import '../domain/shipment_status.dart';
import '../domain/shipment_view.dart';

/// Lays the waiting [operations] over the server's state.
///
/// Pure, so what the user sees offline follows only from the two tables. After
/// a rejected change the later ones on that shipment are not shown as done,
/// because they cannot be sent until the user settles it.
List<ShipmentView> overlayPending({
  required List<CachedShipment> cached,
  required List<PendingOperation> operations,
}) {
  final views = {
    for (final row in cached)
      row.id: ShipmentView(
        shipment: Shipment.fromJson(
          jsonDecode(row.payload) as Map<String, dynamic>,
        ),
        localId: row.localId,
      ),
  };

  for (final operation in operations) {
    final view = switch (operation.type) {
      OperationType.create => ShipmentView(
        shipment: _localShipment(operation),
        localId: operation.shipmentId,
      ),
      OperationType.transition => views[operation.shipmentId],
    };
    // The shipment is no longer visible to this user, so there is nothing to
    // draw the change on. The queue screen still lists it.
    if (view == null) continue;

    final rejected = operation.state == OperationState.rejected;
    final blocked = rejected || view.syncState == SyncState.rejected;
    views[operation.shipmentId] = ShipmentView(
      shipment: operation.type == OperationType.transition && !blocked
          ? _applyTransition(view.shipment, operation)
          : view.shipment,
      localId: view.localId,
      syncState: blocked ? SyncState.rejected : SyncState.pending,
      waitingChanges: view.waitingChanges + 1,
      error: rejected ? operation.lastError : view.error,
    );
  }

  return views.values.toList()
    ..sort((a, b) => b.shipment.createdAt.compareTo(a.shipment.createdAt));
}

Shipment _localShipment(PendingOperation operation) {
  final draft = ShipmentDraft.fromJson(
    jsonDecode(operation.payload) as Map<String, dynamic>,
  );
  final createdAt = operation.createdAt.toUtc();
  return Shipment(
    id: operation.shipmentId,
    customerId: operation.ownerId,
    status: ShipmentStatus.created,
    originCity: draft.originCity,
    destinationCity: draft.destinationCity,
    recipientName: draft.recipientName,
    recipientPhone: draft.recipientPhone,
    packageWeightKg: draft.packageWeightKg,
    declaredValueUsd: draft.declaredValueUsd,
    priority: draft.priority,
    slaDueAt: createdAt.add(draft.priority.sla),
    version: 1,
    notes: draft.notes,
    createdAt: createdAt,
    events: [
      ShipmentEvent(
        id: 'pending-${operation.id}',
        newStatus: ShipmentStatus.created,
        actorId: operation.ownerId,
        hubCity: draft.originCity,
        createdAt: createdAt,
        isPending: true,
      ),
    ],
  );
}

Shipment _applyTransition(Shipment shipment, PendingOperation operation) {
  final request = TransitionRequest.fromJson(
    jsonDecode(operation.payload) as Map<String, dynamic>,
  );
  // The server moved on since this was queued. Show its state, not a guess.
  if (!shipment.status.canMoveTo(request.status)) return shipment;
  return shipment.withEvent(
    ShipmentEvent(
      id: 'pending-${operation.id}',
      previousStatus: shipment.status,
      newStatus: request.status,
      actorId: operation.ownerId,
      hubCity: request.hubCity,
      note: request.note,
      createdAt: operation.createdAt.toUtc(),
      isPending: true,
    ),
  );
}
