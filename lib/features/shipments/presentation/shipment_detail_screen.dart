import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/database/app_database.dart';
import '../../../ui/formats.dart';
import '../../../ui/notice.dart';
import '../../../ui/route_rail.dart';
import '../../../ui/status_label.dart';
import '../../../ui/theme.dart';
import '../domain/shipment.dart';
import '../domain/shipment_status.dart';
import '../domain/shipment_view.dart';
import 'timeline.dart';
import 'transition_sheet.dart';

class ShipmentDetailScreen extends ConsumerWidget {
  const ShipmentDetailScreen({required this.id, super.key});

  /// A server ID, or the ID a shipment had before it was sent.
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shipments = ref.watch(shipmentsProvider);
    final view = shipments.value
        ?.where((candidate) => candidate.matches(id))
        .firstOrNull;
    if (view == null) {
      return Scaffold(
        appBar: AppBar(),
        body: shipments.isLoading
            ? const Center(child: CircularProgressIndicator())
            : _Missing(id: id),
      );
    }

    final user = ref.watch(currentUserProvider);
    final shipment = view.shipment;
    // Nothing more can be sent for this shipment until the refusal is settled.
    final actions = user == null || view.syncState == SyncState.rejected
        ? const <ShipmentStatus>[]
        : shipment.status.actionsFor(user.role);
    return Scaffold(
      appBar: AppBar(
        title: Text(shipment.trackingNumber ?? 'New shipment'),
        titleTextStyle: Theme.of(context).textTheme.titleMedium,
        actions: [
          if (shipment.trackingNumber case final number?)
            IconButton(
              tooltip: 'Copy tracking number',
              icon: const Icon(Icons.copy_outlined),
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                await Clipboard.setData(ClipboardData(text: number));
                messenger.showSnackBar(
                  const SnackBar(content: Text('Tracking number copied')),
                );
              },
            ),
        ],
      ),
      body: _Details(view: view, now: ref.watch(clockProvider)()),
      bottomNavigationBar: actions.isEmpty
          ? null
          : _Actions(shipment: shipment, actions: actions),
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({required this.view, required this.now});

  final ShipmentView view;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shipment = view.shipment;
    final late = shipment.isLate(now);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        RouteHeader(
          origin: shipment.originCity,
          destination: shipment.destinationCity,
          status: shipment.status,
          large: true,
        ),
        const SizedBox(height: 14),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          children: [
            StatusLabel(shipment.status),
            Text(
              formatDeadline(shipment, now),
              style: theme.textTheme.titleSmall!.copyWith(
                color: late
                    ? theme.colorScheme.primary
                    : Palette.of(context).muted,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        if (view.syncState == SyncState.pending)
          Notice(
            message:
                '${plural(view.waitingChanges, 'change', 'changes')} on this '
                'phone, waiting to be sent.',
            icon: Icons.schedule_send_outlined,
            tone: NoticeTone.warning,
          )
        else if (view.syncState == SyncState.rejected)
          RejectedNotice(
            shipmentId: shipment.id,
            waitingChanges: view.waitingChanges,
            error: view.error,
          ),
        const SizedBox(height: 12),
        _Fact('Recipient', shipment.recipientName),
        _Fact('Phone', shipment.recipientPhone),
        _Fact('Weight', '${shipment.packageWeightKg} kg'),
        if (shipment.declaredValueUsd > 0)
          _Fact(
            'Declared value',
            'USD ${shipment.declaredValueUsd.toStringAsFixed(2)}',
          ),
        _Fact('Service', shipment.priority.label),
        if (shipment.notes case final notes?) _Fact('Notes', notes),
        const SizedBox(height: 28),
        Semantics(
          header: true,
          child: Text('History', style: theme.textTheme.titleLarge),
        ),
        const SizedBox(height: 14),
        Timeline(
          entries: [
            for (final event in shipment.events)
              TimelineEntry(
                status: event.newStatus,
                time: event.createdAt,
                place: event.hubCity,
                note: event.note,
                isPending: event.isPending,
              ),
          ],
        ),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 2,
              child: Text(
                label,
                style: text.bodyMedium!.copyWith(
                  color: Palette.of(context).muted,
                ),
              ),
            ),
            Expanded(flex: 3, child: Text(value, style: text.bodyMedium)),
          ],
        ),
      ),
    );
  }
}

/// A refused change, with the two ways out of it.
class RejectedNotice extends ConsumerWidget {
  const RejectedNotice({
    required this.shipmentId,
    required this.waitingChanges,
    this.error,
    super.key,
  });

  final String shipmentId;
  final int waitingChanges;
  final String? error;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = ref.watch(shipmentRepositoryProvider);
    return Notice(
      message:
          'The server refused a change: $error\n'
          'What you see is its current state.',
      icon: Icons.error_outline,
      tone: NoticeTone.error,
      actions: [
        TextButton(
          key: const Key('rejected.discard'),
          onPressed: () => repository?.discardRejected(shipmentId),
          child: Text(
            waitingChanges == 1
                ? 'Discard change'
                : 'Discard $waitingChanges changes',
          ),
        ),
        TextButton(
          onPressed: () => repository?.retryRejected(shipmentId),
          child: const Text('Send again'),
        ),
      ],
    );
  }
}

/// The shipment is not on this device: it was given to another courier, or its
/// new version was discarded. A refused change to it can still be settled.
class _Missing extends ConsumerWidget {
  const _Missing({required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final changes = [
      for (final operation
          in ref.watch(queueProvider).value ?? const <PendingOperation>[])
        if (operation.shipmentId == id) operation,
    ];
    final rejected = changes
        .where((change) => change.state == OperationState.rejected)
        .firstOrNull;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'This shipment is no longer on your list',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 16),
          if (rejected != null)
            RejectedNotice(
              shipmentId: id,
              waitingChanges: changes.length,
              error: rejected.lastError,
            ),
        ],
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.shipment, required this.actions});

  final Shipment shipment;
  final List<ShipmentStatus> actions;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border(top: BorderSide(color: Palette.of(context).line)),
    ),
    child: SafeArea(
      minimum: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          for (final target in actions)
            // The step forward is filled. Going wrong or stopping is not.
            if (target == ShipmentStatus.failedDelivery ||
                target == ShipmentStatus.cancelled)
              OutlinedButton(
                key: Key('action.${target.apiValue}'),
                onPressed: () => _open(context, target),
                child: Text(transitionLabel(shipment.status, target)),
              )
            else
              FilledButton(
                key: Key('action.${target.apiValue}'),
                onPressed: () => _open(context, target),
                child: Text(transitionLabel(shipment.status, target)),
              ),
        ],
      ),
    ),
  );

  void _open(BuildContext context, ShipmentStatus target) =>
      showTransitionSheet(context, shipment: shipment, target: target);
}
