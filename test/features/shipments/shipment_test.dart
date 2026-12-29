import 'package:courierflow_mobile/features/shipments/domain/shipment.dart';
import 'package:courierflow_mobile/features/shipments/domain/shipment_status.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> shipmentJson() => {
  'id': 's-1',
  'tracking_number': 'CF-261229-0A1B2C3D',
  'customer_id': 'u-1',
  'assigned_courier_id': 'u-2',
  'status': 'in_transit',
  'origin_city': 'Addis Ababa',
  'destination_city': 'Hawassa',
  'recipient_name': 'Sample Recipient',
  'recipient_phone': '+000 000 0001',
  'package_weight_kg': 2,
  'declared_value_usd': 40.5,
  'priority': 'express',
  'sla_due_at': '2026-12-30T08:00:00Z',
  'delivered_at': null,
  'version': 4,
  'notes': null,
  'created_at': '2026-12-29T08:00:00Z',
  'updated_at': '2026-12-29T09:00:00Z',
  'events': [
    {
      'id': 'e-1',
      'previous_status': null,
      'new_status': 'created',
      'actor_id': 'u-1',
      'hub_city': 'Addis Ababa',
      'note': 'Shipment registered.',
      'created_at': '2026-12-29T08:00:00Z',
    },
  ],
};

void main() {
  test('survives a round trip through JSON', () {
    final first = Shipment.fromJson(shipmentJson());
    final second = Shipment.fromJson(first.toJson());

    expect(second.toJson(), first.toJson());
    expect(second.packageWeightKg, 2.0);
    expect(second.events.single.previousStatus, isNull);
  });

  test('reads a timestamp without a zone as UTC', () {
    expect(
      parseApiDate('2026-12-29T08:00:00.123456'),
      DateTime.utc(2026, 12, 29, 8, 0, 0, 123, 456),
    );
    expect(
      parseApiDate('2026-12-29T11:00:00+03:00'),
      DateTime.utc(2026, 12, 29, 8),
    );
  });

  test('is late only while it is still open', () {
    final shipment = Shipment.fromJson(shipmentJson());
    final afterDeadline = DateTime.utc(2026, 12, 30, 9);
    final delivered = shipment.withEvent(
      ShipmentEvent(
        id: 'e-2',
        previousStatus: ShipmentStatus.inTransit,
        newStatus: ShipmentStatus.delivered,
        actorId: 'u-2',
        createdAt: afterDeadline,
      ),
    );

    expect(shipment.isLate(afterDeadline), isTrue);
    expect(delivered.isLate(afterDeadline), isFalse);
    expect(delivered.deliveredAt, afterDeadline);
    expect(delivered.version, shipment.version + 1);
  });
}
