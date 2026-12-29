import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../app/router.dart';
import '../../../core/database/app_database.dart';
import '../../../ui/formats.dart';
import '../../../ui/notice.dart';
import '../../../ui/theme.dart';
import '../../shift/data/shift_status_notifier.dart';
import '../../shift/presentation/shift_controller.dart';
import '../../shipments/data/shipment_api.dart';
import '../../shipments/domain/shipment.dart';
import '../domain/user.dart';

class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    if (user == null) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Text(user.fullName, style: text.headlineSmall),
          Text(
            '${user.role.label}, ${user.email}',
            style: text.bodyMedium!.copyWith(color: Palette.of(context).muted),
          ),
          const SizedBox(height: 24),
          if (user.role == UserRole.courier) ...[
            const _ShiftSwitch(),
            const TearLine(),
          ],
          if (ref.watch(mockAdapterProvider) != null) ...[
            const _OfflineSwitch(),
            const TearLine(),
          ],
          const SizedBox(height: 24),
          const _Queue(),
          const SizedBox(height: 32),
          OutlinedButton(
            key: const Key('account.signOut'),
            onPressed: () => _signOut(context, ref),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
  }

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final waiting = ref.read(queueProvider).value?.length ?? 0;
    final controller = ref.read(authStateProvider.notifier);
    if (waiting > 0) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Sign out and lose changes?'),
          content: Text(
            '${plural(waiting, 'change has', 'changes have')} not been sent. '
            'Signing out deletes them from this phone.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Stay signed in'),
            ),
            TextButton(
              key: const Key('account.confirmSignOut'),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Sign out'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    await controller.signOut();
  }
}

class _ShiftSwitch extends ConsumerWidget {
  const _ShiftSwitch();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shift = ref.watch(shiftProvider);
    return SwitchListTile(
      key: const Key('account.shift'),
      contentPadding: const EdgeInsets.symmetric(vertical: 4),
      title: const Text('On shift'),
      subtitle: Text(switch (shift.notification) {
        ShiftNotificationResult.permissionDenied =>
          'Notifications are off for CourierFlow, so your shift only shows '
              'here. You can allow them in the system settings.',
        ShiftNotificationResult.unavailable =>
          'This phone cannot show a shift notification.',
        ShiftNotificationResult.shown =>
          'A notification shows how many deliveries are open.',
        null => 'Shows your open deliveries in a notification.',
      }),
      value: shift.onShift,
      onChanged: (on) {
        final controller = ref.read(shiftProvider.notifier);
        unawaited(on ? controller.start() : controller.end());
      },
    );
  }
}

/// Only in the demo: takes the mock network away, to try the offline queue.
class _OfflineSwitch extends ConsumerStatefulWidget {
  const _OfflineSwitch();

  @override
  ConsumerState<_OfflineSwitch> createState() => _OfflineSwitchState();
}

class _OfflineSwitchState extends ConsumerState<_OfflineSwitch> {
  @override
  Widget build(BuildContext context) {
    final adapter = ref.watch(mockAdapterProvider)!;
    return SwitchListTile(
      key: const Key('demo.offline'),
      contentPadding: const EdgeInsets.symmetric(vertical: 4),
      title: const Text('Work offline (demo)'),
      subtitle: const Text(
        'Changes you make wait on this phone until you turn this off.',
      ),
      value: adapter.offline,
      onChanged: (offline) {
        setState(() => adapter.offline = offline);
        unawaited(ref.read(syncEngineProvider).sync());
      },
    );
  }
}

class _Queue extends ConsumerWidget {
  const _Queue();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final queue = ref.watch(queueProvider).value ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text('Changes on this phone', style: text.titleLarge),
        ),
        const SizedBox(height: 8),
        if (queue.isEmpty)
          Text(
            'Everything has been sent.',
            style: text.bodyMedium!.copyWith(color: Palette.of(context).muted),
          )
        else
          for (final operation in queue) _QueueEntry(operation),
      ],
    );
  }
}

class _QueueEntry extends StatelessWidget {
  const _QueueEntry(this.operation);

  final PendingOperation operation;

  String get _title {
    final payload = jsonDecode(operation.payload) as Map<String, dynamic>;
    return switch (operation.type) {
      OperationType.create => () {
        final draft = ShipmentDraft.fromJson(payload);
        return 'New shipment to ${draft.destinationCity}';
      }(),
      OperationType.transition =>
        'Status change to '
            '${TransitionRequest.fromJson(payload).status.label.toLowerCase()}',
    };
  }

  @override
  Widget build(BuildContext context) {
    final rejected = operation.state == OperationState.rejected;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        rejected ? Icons.error_outline : Icons.schedule,
        color: rejected ? Theme.of(context).colorScheme.primary : null,
      ),
      title: Text(_title),
      subtitle: Text(
        rejected
            ? 'Refused: ${operation.lastError}'
            : 'Made ${formatDateTime(operation.createdAt)}, waiting to send',
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => context.go(Routes.shipment(operation.shipmentId)),
    );
  }
}
