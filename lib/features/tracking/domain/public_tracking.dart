import '../../shipments/domain/shipment.dart';
import '../../shipments/domain/shipment_status.dart';

class TrackingMilestone {
  const TrackingMilestone({
    required this.status,
    required this.occurredAt,
    this.hubCity,
  });

  factory TrackingMilestone.fromJson(Map<String, dynamic> json) =>
      TrackingMilestone(
        status: ShipmentStatus.fromApi(json['status'] as String),
        hubCity: json['hub_city'] as String?,
        occurredAt: parseApiDate(json['occurred_at'] as String),
      );

  final ShipmentStatus status;
  final String? hubCity;
  final DateTime occurredAt;
}

/// What anyone with a tracking number may see. The API leaves out the
/// recipient, the notes and the staff involved.
class PublicTracking {
  const PublicTracking({
    required this.trackingNumber,
    required this.status,
    required this.originCity,
    required this.destinationCity,
    required this.priority,
    required this.milestones,
  });

  factory PublicTracking.fromJson(Map<String, dynamic> json) => PublicTracking(
    trackingNumber: json['tracking_number'] as String,
    status: ShipmentStatus.fromApi(json['status'] as String),
    originCity: json['origin_city'] as String,
    destinationCity: json['destination_city'] as String,
    priority: ShipmentPriority.values.byName(json['priority'] as String),
    milestones: [
      for (final milestone in json['milestones'] as List<dynamic>)
        TrackingMilestone.fromJson(milestone as Map<String, dynamic>),
    ],
  );

  final String trackingNumber;
  final ShipmentStatus status;
  final String originCity;
  final String destinationCity;
  final ShipmentPriority priority;
  final List<TrackingMilestone> milestones;
}
