import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../app/router.dart';
import '../../../ui/formats.dart';
import '../../../ui/notice.dart';
import '../../../ui/route_rail.dart';
import '../../../ui/status_label.dart';
import '../../../ui/theme.dart';
import '../../auth/domain/user.dart';
import '../domain/shipment.dart';
import '../domain/shipment_status.dart';
import '../domain/shipment_view.dart';
import '../sync/sync_engine.dart';
import 'sync_banner.dart';

enum _Filter {
  open('Open'),
  delivered('Delivered'),
  all('All');

  const _Filter(this.label);

  final String label;

  bool accepts(ShipmentView view) => switch (this) {
    open =>
      !view.shipment.status.isTerminal || view.syncState != SyncState.synced,
    delivered => view.shipment.status == ShipmentStatus.delivered,
    all => true,
  };
}

class ShipmentsScreen extends ConsumerStatefulWidget {
  const ShipmentsScreen({super.key});

  @override
  ConsumerState<ShipmentsScreen> createState() => _ShipmentsScreenState();
}

class _ShipmentsScreenState extends ConsumerState<ShipmentsScreen> {
  _Filter _filter = _Filter.open;

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(currentUserProvider)?.role ?? UserRole.customer;
    final shipments = ref.watch(shipmentsProvider);
    final status = ref.watch(syncStatusProvider);
    final views = shipments.value ?? const <ShipmentView>[];
    final visible = views.where(_filter.accepts).toList();
    final isFirstLoad =
        shipments.isLoading ||
        views.isEmpty &&
            status.phase == SyncPhase.syncing &&
            status.lastSyncedAt == null;

    return Scaffold(
      appBar: AppBar(
        title: Text(switch (role) {
          UserRole.courier => 'Your deliveries',
          UserRole.customer => 'Your shipments',
          _ => 'All shipments',
        }),
      ),
      floatingActionButton: role.canCreateShipments
          ? FloatingActionButton.extended(
              key: const Key('shipments.create'),
              onPressed: () => context.go(Routes.newShipment),
              icon: const Icon(Icons.add),
              label: const Text('New shipment'),
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Theme.of(context).colorScheme.onPrimary,
              elevation: 0,
              shape: const StadiumBorder(),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: () => ref.read(syncEngineProvider).sync(),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            const SliverToBoxAdapter(child: SyncBanner()),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Wrap(
                  spacing: 8,
                  children: [
                    for (final filter in _Filter.values)
                      ChoiceChip(
                        key: Key('filter.${filter.name}'),
                        label: Text(filter.label),
                        selected: _filter == filter,
                        onSelected: (_) => setState(() => _filter = filter),
                      ),
                  ],
                ),
              ),
            ),
            if (isFirstLoad)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: CircularProgressIndicator(
                    semanticsLabel: 'Loading shipments',
                  ),
                ),
              )
            else if (visible.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _Empty(role: role, filter: _filter),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.only(bottom: 96),
                sliver: SliverList.separated(
                  itemCount: visible.length,
                  separatorBuilder: (_, _) => const TearLine(),
                  itemBuilder: (_, index) => _Waybill(
                    key: ValueKey(visible[index].shipment.id),
                    view: visible[index],
                    now: ref.watch(clockProvider)(),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// One shipment as a strip of the list, like a label on a roll.
class _Waybill extends StatelessWidget {
  const _Waybill({required this.view, required this.now, super.key});

  final ShipmentView view;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = Palette.of(context);
    final shipment = view.shipment;
    final late = shipment.isLate(now);
    final small = theme.textTheme.bodySmall!;
    return InkWell(
      onTap: () => context.go(Routes.shipment(shipment.id)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 12,
              children: [
                Text(
                  shipment.trackingNumber ?? 'Number follows after sending',
                  style: small.copyWith(color: palette.muted),
                ),
                if (shipment.priority == ShipmentPriority.express)
                  Text(
                    'Express',
                    style: small.copyWith(fontWeight: FontWeight.w600),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            RouteHeader(
              origin: shipment.originCity,
              destination: shipment.destinationCity,
              status: shipment.status,
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 4,
              children: [
                StatusLabel(shipment.status),
                Text(
                  formatDeadline(shipment, now),
                  style: small.copyWith(
                    color: late ? theme.colorScheme.primary : palette.muted,
                    fontWeight: late ? FontWeight.w600 : null,
                  ),
                ),
              ],
            ),
            if (view.syncState != SyncState.synced) ...[
              const SizedBox(height: 10),
              SyncBadge(view),
            ],
          ],
        ),
      ),
    );
  }
}

/// Marks a shipment that differs from what the server has.
class SyncBadge extends StatelessWidget {
  const SyncBadge(this.view, {super.key});

  final ShipmentView view;

  @override
  Widget build(BuildContext context) {
    final rejected = view.syncState == SyncState.rejected;
    final palette = Palette.of(context);
    final color = rejected
        ? Theme.of(context).colorScheme.primary
        : palette.warning;
    return Row(
      key: const Key('sync.badge'),
      children: [
        Icon(
          rejected ? Icons.error_outline : Icons.schedule_send_outlined,
          size: 18,
          color: color,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            rejected
                ? 'A change was refused'
                : '${plural(view.waitingChanges, 'change', 'changes')} '
                      'waiting to send',
            style: Theme.of(
              context,
            ).textTheme.labelMedium!.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.role, required this.filter});

  final UserRole role;
  final _Filter filter;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final (title, hint) = switch ((filter, role)) {
      (_Filter.delivered, _) => (
        'Nothing delivered yet',
        'Shipments appear here once they reach their recipient.',
      ),
      (_, UserRole.courier) => (
        'No deliveries assigned',
        'A dispatcher assigns them. Pull down to check again.',
      ),
      (_, _) => (
        'No shipments here',
        'Register one with New shipment. It also works offline.',
      ),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 48, 20, 96),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: text.headlineSmall),
          const SizedBox(height: 8),
          Text(
            hint,
            style: text.bodyMedium!.copyWith(color: Palette.of(context).muted),
          ),
        ],
      ),
    );
  }
}
