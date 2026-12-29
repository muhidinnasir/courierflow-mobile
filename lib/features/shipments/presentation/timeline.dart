import 'package:material_ui/material_ui.dart';

import '../../../ui/formats.dart';
import '../../../ui/status_label.dart';
import '../../../ui/theme.dart';
import '../domain/shipment_status.dart';

class TimelineEntry {
  const TimelineEntry({
    required this.status,
    required this.time,
    this.place,
    this.note,
    this.isPending = false,
  });

  final ShipmentStatus status;
  final DateTime time;
  final String? place;
  final String? note;
  final bool isPending;
}

/// A shipment's history, newest first. Entries are never edited or removed.
class Timeline extends StatelessWidget {
  const Timeline({required this.entries, super.key});

  final List<TimelineEntry> entries;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final (index, entry) in entries.reversed.indexed)
        _TimelineRow(entry: entry, isLast: index == entries.length - 1),
    ],
  );
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({required this.entry, required this.isLast});

  final TimelineEntry entry;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = Palette.of(context);
    final muted = theme.textTheme.bodySmall!.copyWith(color: palette.muted);
    return MergeSemantics(
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Column(
              children: [
                Icon(entry.status.icon, color: entry.status.color(context)),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 1.5,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: palette.line,
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(entry.status.label, style: theme.textTheme.titleSmall),
                    Text(
                      [?entry.place, formatDateTime(entry.time)].join(', '),
                      style: muted,
                    ),
                    if (entry.note case final note?)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(note, style: theme.textTheme.bodyMedium),
                      ),
                    if (entry.isPending)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Only on this phone so far',
                          style: muted.copyWith(color: palette.warning),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
