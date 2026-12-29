import 'shipment_status.dart';

enum ShipmentPriority {
  standard('Standard', Duration(hours: 72)),
  express('Express', Duration(hours: 24));

  const ShipmentPriority(this.label, this.sla);

  final String label;
  final Duration sla;
}

/// One entry of the append-only history.
class ShipmentEvent {
  const ShipmentEvent({
    required this.id,
    required this.newStatus,
    required this.actorId,
    required this.createdAt,
    this.previousStatus,
    this.hubCity,
    this.note,
    this.isPending = false,
  });

  factory ShipmentEvent.fromJson(Map<String, dynamic> json) => ShipmentEvent(
    id: json['id'] as String,
    previousStatus: switch (json['previous_status']) {
      final String value => ShipmentStatus.fromApi(value),
      _ => null,
    },
    newStatus: ShipmentStatus.fromApi(json['new_status'] as String),
    actorId: json['actor_id'] as String,
    hubCity: json['hub_city'] as String?,
    note: json['note'] as String?,
    createdAt: parseApiDate(json['created_at'] as String),
  );

  final String id;
  final ShipmentStatus? previousStatus;
  final ShipmentStatus newStatus;
  final String actorId;
  final String? hubCity;
  final String? note;
  final DateTime createdAt;

  /// True while the change exists only on this device.
  final bool isPending;

  Map<String, dynamic> toJson() => {
    'id': id,
    'previous_status': previousStatus?.apiValue,
    'new_status': newStatus.apiValue,
    'actor_id': actorId,
    'hub_city': hubCity,
    'note': note,
    'created_at': createdAt.toUtc().toIso8601String(),
  };
}

class Shipment {
  const Shipment({
    required this.id,
    required this.customerId,
    required this.status,
    required this.originCity,
    required this.destinationCity,
    required this.recipientName,
    required this.recipientPhone,
    required this.packageWeightKg,
    required this.declaredValueUsd,
    required this.priority,
    required this.slaDueAt,
    required this.version,
    required this.createdAt,
    required this.events,
    this.trackingNumber,
    this.assignedCourierId,
    this.deliveredAt,
    this.notes,
  });

  factory Shipment.fromJson(Map<String, dynamic> json) => Shipment(
    id: json['id'] as String,
    trackingNumber: json['tracking_number'] as String?,
    customerId: json['customer_id'] as String,
    assignedCourierId: json['assigned_courier_id'] as String?,
    status: ShipmentStatus.fromApi(json['status'] as String),
    originCity: json['origin_city'] as String,
    destinationCity: json['destination_city'] as String,
    recipientName: json['recipient_name'] as String,
    recipientPhone: json['recipient_phone'] as String,
    packageWeightKg: (json['package_weight_kg'] as num).toDouble(),
    declaredValueUsd: (json['declared_value_usd'] as num).toDouble(),
    priority: ShipmentPriority.values.byName(json['priority'] as String),
    slaDueAt: parseApiDate(json['sla_due_at'] as String),
    deliveredAt: switch (json['delivered_at']) {
      final String value => parseApiDate(value),
      _ => null,
    },
    version: json['version'] as int,
    notes: json['notes'] as String?,
    createdAt: parseApiDate(json['created_at'] as String),
    events: [
      for (final event in json['events'] as List<dynamic>? ?? const [])
        ShipmentEvent.fromJson(event as Map<String, dynamic>),
    ],
  );

  final String id;

  /// Null until the server has registered the shipment.
  final String? trackingNumber;
  final String customerId;
  final String? assignedCourierId;
  final ShipmentStatus status;
  final String originCity;
  final String destinationCity;
  final String recipientName;
  final String recipientPhone;
  final double packageWeightKg;
  final double declaredValueUsd;
  final ShipmentPriority priority;
  final DateTime slaDueAt;
  final DateTime? deliveredAt;

  /// Starts at 1 and grows by one with every event.
  final int version;
  final String? notes;
  final DateTime createdAt;
  final List<ShipmentEvent> events;

  bool isLate(DateTime now) =>
      !status.isTerminal && now.toUtc().isAfter(slaDueAt.toUtc());

  /// This shipment as it will look once [event] is accepted.
  Shipment withEvent(ShipmentEvent event) => Shipment(
    id: id,
    trackingNumber: trackingNumber,
    customerId: customerId,
    assignedCourierId: assignedCourierId,
    status: event.newStatus,
    originCity: originCity,
    destinationCity: destinationCity,
    recipientName: recipientName,
    recipientPhone: recipientPhone,
    packageWeightKg: packageWeightKg,
    declaredValueUsd: declaredValueUsd,
    priority: priority,
    slaDueAt: slaDueAt,
    deliveredAt: event.newStatus == ShipmentStatus.delivered
        ? event.createdAt
        : deliveredAt,
    version: version + 1,
    notes: notes,
    createdAt: createdAt,
    events: [...events, event],
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'tracking_number': trackingNumber,
    'customer_id': customerId,
    'assigned_courier_id': assignedCourierId,
    'status': status.apiValue,
    'origin_city': originCity,
    'destination_city': destinationCity,
    'recipient_name': recipientName,
    'recipient_phone': recipientPhone,
    'package_weight_kg': packageWeightKg,
    'declared_value_usd': declaredValueUsd,
    'priority': priority.name,
    'sla_due_at': slaDueAt.toUtc().toIso8601String(),
    'delivered_at': deliveredAt?.toUtc().toIso8601String(),
    'version': version,
    'notes': notes,
    'created_at': createdAt.toUtc().toIso8601String(),
    'events': [for (final event in events) event.toJson()],
  };
}

/// Input for a new shipment. Limits match `ShipmentCreateRequest` in the API.
class ShipmentDraft {
  const ShipmentDraft({
    required this.originCity,
    required this.destinationCity,
    required this.recipientName,
    required this.recipientPhone,
    required this.packageWeightKg,
    this.declaredValueUsd = 0,
    this.priority = ShipmentPriority.standard,
    this.notes,
  });

  factory ShipmentDraft.fromJson(Map<String, dynamic> json) => ShipmentDraft(
    originCity: json['origin_city'] as String,
    destinationCity: json['destination_city'] as String,
    recipientName: json['recipient_name'] as String,
    recipientPhone: json['recipient_phone'] as String,
    packageWeightKg: (json['package_weight_kg'] as num).toDouble(),
    declaredValueUsd: (json['declared_value_usd'] as num).toDouble(),
    priority: ShipmentPriority.values.byName(json['priority'] as String),
    notes: json['notes'] as String?,
  );

  final String originCity;
  final String destinationCity;
  final String recipientName;
  final String recipientPhone;
  final double packageWeightKg;
  final double declaredValueUsd;
  final ShipmentPriority priority;
  final String? notes;

  Map<String, dynamic> toJson() => {
    'origin_city': originCity,
    'destination_city': destinationCity,
    'recipient_name': recipientName,
    'recipient_phone': recipientPhone,
    'package_weight_kg': packageWeightKg,
    'declared_value_usd': declaredValueUsd,
    'priority': priority.name,
    'notes': notes,
  };
}

/// Reads an API timestamp as UTC.
///
/// SQLite drops the offset, so a development API can return a value without a
/// zone. Those are UTC too, and must not be read as local time.
DateTime parseApiDate(String value) {
  final hasZone = RegExp(r'(Z|[+-]\d{2}:?\d{2})$').hasMatch(value);
  return DateTime.parse(hasZone ? value : '${value}Z').toUtc();
}
