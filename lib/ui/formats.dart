import 'package:intl/intl.dart';

import '../features/shipments/domain/shipment.dart';
import '../features/shipments/domain/shipment_status.dart';

String formatDateTime(DateTime time) =>
    DateFormat('d MMM, HH:mm').format(time.toLocal());

/// Rounds down, so a deadline is never made to look further away than it is.
String formatSpan(Duration span) {
  if (span.inMinutes < 1) return 'less than a minute';
  if (span.inHours < 1) return '${span.inMinutes} min';
  if (span.inHours < 48) return '${span.inHours} h';
  return '${span.inDays} days';
}

/// The deadline in the words a courier needs: how long is left, or how late.
String formatDeadline(Shipment shipment, DateTime now) {
  final delivered = shipment.deliveredAt;
  if (shipment.status == ShipmentStatus.delivered && delivered != null) {
    return 'Delivered ${formatDateTime(delivered)}';
  }
  if (shipment.status.isTerminal) return 'Closed';
  final left = shipment.slaDueAt.difference(now.toUtc());
  return left.isNegative
      ? 'Late by ${formatSpan(left.abs())}'
      : 'Due in ${formatSpan(left)}';
}

String plural(int count, String one, String many) =>
    '$count ${count == 1 ? one : many}';
