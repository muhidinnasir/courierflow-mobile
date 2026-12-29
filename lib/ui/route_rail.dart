import 'package:material_ui/material_ui.dart';

import '../features/shipments/domain/shipment_status.dart';
import 'theme.dart';

/// How far a parcel has come, drawn as the road it travels.
///
/// Each stop is a step of the lifecycle. The road is solid behind the parcel
/// and dashed ahead of it. A failed delivery breaks it before the last stop,
/// and a cancelled shipment has no road left.
class RouteRail extends StatelessWidget {
  const RouteRail({required this.status, super.key});

  static const _stops = [
    ShipmentStatus.created,
    ShipmentStatus.assigned,
    ShipmentStatus.pickedUp,
    ShipmentStatus.inTransit,
    ShipmentStatus.delivered,
  ];

  final ShipmentStatus status;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final palette = Palette.of(context);
    final step = switch (status) {
      ShipmentStatus.failedDelivery => 3,
      ShipmentStatus.cancelled => 0,
      _ => _stops.indexOf(status),
    };
    return Semantics(
      label: switch (status) {
        ShipmentStatus.cancelled => 'Route closed',
        ShipmentStatus.failedDelivery => 'Stopped before the last step',
        _ => 'Step ${step + 1} of ${_stops.length}',
      },
      child: CustomPaint(
        size: const Size(double.infinity, 18),
        painter: _RailPainter(
          step: step,
          stops: _stops.length,
          failed: status == ShipmentStatus.failedDelivery,
          cancelled: status == ShipmentStatus.cancelled,
          done: status == ShipmentStatus.delivered,
          ink: colors.onSurface,
          ahead: palette.muted,
          accent: status == ShipmentStatus.delivered
              ? palette.success
              : colors.primary,
          page: colors.surface,
          rightToLeft: Directionality.of(context) == TextDirection.rtl,
        ),
      ),
    );
  }
}

class _RailPainter extends CustomPainter {
  const _RailPainter({
    required this.step,
    required this.stops,
    required this.failed,
    required this.cancelled,
    required this.done,
    required this.ink,
    required this.ahead,
    required this.accent,
    required this.page,
    required this.rightToLeft,
  });

  final int step;
  final int stops;
  final bool failed;
  final bool cancelled;
  final bool done;
  final Color ink;
  final Color ahead;
  final Color accent;
  final Color page;
  final bool rightToLeft;

  @override
  void paint(Canvas canvas, Size size) {
    if (rightToLeft) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    const radius = 7.0;
    final y = size.height / 2;
    final gap = (size.width - radius * 2) / (stops - 1);
    double stop(int index) => radius + gap * index;

    final road = Paint()
      ..color = ink
      ..strokeWidth = 2.5;
    final dashes = Paint()
      ..color = ahead
      ..strokeWidth = 1.5;

    final travelled = failed ? stop(3) + gap * 0.5 : stop(step);
    if (!cancelled) {
      canvas.drawLine(Offset(radius, y), Offset(travelled, y), road);
    }
    for (var x = travelled + 5; x < stop(stops - 1) - radius; x += 7) {
      canvas.drawLine(Offset(x, y), Offset(x + 3, y), dashes);
    }

    final ring = Paint()
      ..color = ahead
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (var index = 0; index < stops; index++) {
      final center = Offset(stop(index), y);
      final reached = index <= step && !cancelled;
      if (reached) {
        final isParcel = index == step && !failed;
        canvas.drawCircle(
          center,
          isParcel ? radius : 3.5,
          Paint()..color = isParcel ? accent : ink,
        );
        if (isParcel && !done) {
          canvas.drawCircle(center, 2.5, Paint()..color = page);
        }
      } else {
        canvas
          ..drawCircle(center, 3.5, Paint()..color = page)
          ..drawCircle(center, 3.5, ring);
      }
    }

    if (failed) {
      final cross = Paint()
        ..color = accent
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      final center = Offset(travelled, y);
      canvas
        ..drawCircle(center, 9, Paint()..color = page)
        ..drawLine(
          center.translate(-4.5, -4.5),
          center.translate(4.5, 4.5),
          cross,
        )
        ..drawLine(
          center.translate(4.5, -4.5),
          center.translate(-4.5, 4.5),
          cross,
        );
    }
  }

  @override
  bool shouldRepaint(_RailPainter old) =>
      old.step != step ||
      old.failed != failed ||
      old.cancelled != cancelled ||
      old.ink != ink ||
      old.accent != accent ||
      old.rightToLeft != rightToLeft;
}

/// The two ends of a trip, with the rail between them.
class RouteHeader extends StatelessWidget {
  const RouteHeader({
    required this.origin,
    required this.destination,
    required this.status,
    this.large = false,
    super.key,
  });

  final String origin;
  final String destination;
  final ShipmentStatus status;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final style = large ? text.headlineMedium : text.titleLarge;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MergeSemantics(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: Text(origin, style: style)),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  destination,
                  style: style,
                  textAlign: TextAlign.end,
                  semanticsLabel: 'to $destination',
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: large ? 14 : 8),
        RouteRail(status: status),
      ],
    );
  }
}
