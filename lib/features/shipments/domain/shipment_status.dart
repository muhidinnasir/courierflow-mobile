import '../../auth/domain/user.dart';

/// Shipment lifecycle, mirroring `app/domain/state_machine.py` in the API.
///
/// The server stays the authority. This copy exists so the app can offer only
/// valid actions, and check a change that is queued while there is no network.
enum ShipmentStatus {
  created('created', 'Created'),
  assigned('assigned', 'Assigned'),
  pickedUp('picked_up', 'Picked up'),
  inTransit('in_transit', 'In transit'),
  failedDelivery('failed_delivery', 'Delivery failed'),
  delivered('delivered', 'Delivered'),
  cancelled('cancelled', 'Cancelled');

  const ShipmentStatus(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static ShipmentStatus fromApi(String value) =>
      values.firstWhere((status) => status.apiValue == value);

  Set<ShipmentStatus> get next => switch (this) {
    created => const {assigned, cancelled},
    assigned => const {pickedUp, cancelled},
    pickedUp => const {inTransit},
    inTransit => const {delivered, failedDelivery},
    failedDelivery => const {inTransit, cancelled},
    delivered || cancelled => const {},
  };

  bool get isTerminal => next.isEmpty;

  bool canMoveTo(ShipmentStatus target) => next.contains(target);

  /// Transitions [role] may apply from this status, in the order to show them.
  ///
  /// [assigned] is never offered: it needs a courier, and the API sets it
  /// through its own `/assign` endpoint.
  List<ShipmentStatus> actionsFor(UserRole role) => [
    for (final target in const [
      pickedUp,
      inTransit,
      delivered,
      failedDelivery,
      cancelled,
    ])
      if (canMoveTo(target) && _roleMayApply(role, target)) target,
  ];

  static bool _roleMayApply(UserRole role, ShipmentStatus target) =>
      switch (role) {
        UserRole.admin || UserRole.dispatcher => true,
        UserRole.courier => target != cancelled,
        UserRole.customer => target == cancelled,
      };
}
