import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/database/app_database.dart';
import '../../../ui/formats.dart';
import '../../../ui/notice.dart';
import '../sync/sync_engine.dart';

/// Says what is waiting on this phone. Shows nothing when all is sent.
class SyncBanner extends ConsumerWidget {
  const SyncBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(syncStatusProvider);
    final queue = ref.watch(queueProvider).value ?? const [];
    final rejected = queue
        .where((operation) => operation.state == OperationState.rejected)
        .length;
    final waiting = queue.length - rejected;
    final changes = plural(waiting, 'change is', 'changes are');

    final (message, icon, tone) = switch (status.phase) {
      SyncPhase.offline => (
        waiting == 0
            ? 'You are offline. This is the last known state.'
            : 'You are offline. $changes saved here and will be sent when '
                  'the connection is back.',
        Icons.cloud_off_outlined,
        NoticeTone.warning,
      ),
      SyncPhase.failed => (
        '${status.message} '
            '${waiting == 0 ? '' : '$changes waiting to be sent.'}',
        Icons.sync_problem_outlined,
        NoticeTone.warning,
      ),
      _ when rejected > 0 => (
        '${plural(rejected, 'change was', 'changes were')} refused by the '
            'server. Open the shipment to decide what to do.',
        Icons.error_outline,
        NoticeTone.error,
      ),
      _ => (null, null, NoticeTone.plain),
    };
    if (message == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
      child: Notice(
        key: const Key('sync.banner'),
        message: message.trim(),
        icon: icon,
        tone: tone,
        actions: [
          if (tone == NoticeTone.warning)
            TextButton(
              onPressed: () => unawaited(ref.read(syncEngineProvider).sync()),
              child: const Text('Try now'),
            ),
        ],
      ),
    );
  }
}
