import 'package:material_ui/material_ui.dart';

import '../features/shipments/domain/shipment_status.dart';
import 'theme.dart';

extension ShipmentStatusStyle on ShipmentStatus {
  IconData get icon => switch (this) {
    ShipmentStatus.created => Icons.receipt_long_outlined,
    ShipmentStatus.assigned => Icons.person_outline,
    ShipmentStatus.pickedUp => Icons.inventory_2_outlined,
    ShipmentStatus.inTransit => Icons.local_shipping_outlined,
    ShipmentStatus.failedDelivery => Icons.error_outline,
    ShipmentStatus.delivered => Icons.check_circle_outline,
    ShipmentStatus.cancelled => Icons.block,
  };

  Color color(BuildContext context) => switch (this) {
    ShipmentStatus.failedDelivery => Theme.of(context).colorScheme.primary,
    ShipmentStatus.delivered => Palette.of(context).success,
    ShipmentStatus.cancelled => Palette.of(context).muted,
    _ => Theme.of(context).colorScheme.onSurface,
  };
}

/// A status as icon and words, so colour is never the only signal.
class StatusLabel extends StatelessWidget {
  const StatusLabel(this.status, {super.key});

  final ShipmentStatus status;

  @override
  Widget build(BuildContext context) {
    final color = status.color(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(status.icon, size: 18, color: color),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            status.label,
            style: Theme.of(
              context,
            ).textTheme.titleSmall!.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}
