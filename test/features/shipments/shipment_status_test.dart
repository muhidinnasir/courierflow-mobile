import 'package:courierflow_mobile/features/auth/domain/user.dart';
import 'package:courierflow_mobile/features/shipments/domain/shipment_status.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const created = ShipmentStatus.created;
  const assigned = ShipmentStatus.assigned;
  const pickedUp = ShipmentStatus.pickedUp;
  const inTransit = ShipmentStatus.inTransit;
  const failed = ShipmentStatus.failedDelivery;
  const delivered = ShipmentStatus.delivered;
  const cancelled = ShipmentStatus.cancelled;

  test('allows exactly the transitions of the API state machine', () {
    const expected = {
      created: {assigned, cancelled},
      assigned: {pickedUp, cancelled},
      pickedUp: {inTransit},
      inTransit: {delivered, failed},
      failed: {inTransit, cancelled},
      delivered: <ShipmentStatus>{},
      cancelled: <ShipmentStatus>{},
    };

    for (final from in ShipmentStatus.values) {
      for (final to in ShipmentStatus.values) {
        expect(
          from.canMoveTo(to),
          expected[from]!.contains(to),
          reason: '${from.apiValue} to ${to.apiValue}',
        );
      }
    }
  });

  test('couriers move parcels but cannot cancel them', () {
    expect(assigned.actionsFor(UserRole.courier), [pickedUp]);
    expect(inTransit.actionsFor(UserRole.courier), [delivered, failed]);
    expect(failed.actionsFor(UserRole.courier), [inTransit]);
  });

  test('customers can only cancel, and only before pickup', () {
    expect(created.actionsFor(UserRole.customer), [cancelled]);
    expect(assigned.actionsFor(UserRole.customer), [cancelled]);
    expect(pickedUp.actionsFor(UserRole.customer), isEmpty);
  });

  test('assigned is never offered, because it needs a courier', () {
    for (final role in UserRole.values) {
      expect(created.actionsFor(role), isNot(contains(assigned)));
    }
  });

  test('terminal statuses offer nothing to anyone', () {
    for (final role in UserRole.values) {
      expect(delivered.actionsFor(role), isEmpty);
      expect(cancelled.actionsFor(role), isEmpty);
    }
  });
}
