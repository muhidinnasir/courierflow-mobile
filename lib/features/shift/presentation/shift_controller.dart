import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../shipments/domain/shipment_status.dart';
import '../data/shift_status_notifier.dart';

class ShiftState {
  const ShiftState({this.onShift = false, this.notification});

  final bool onShift;

  /// What happened to the notification. Being on shift does not depend on it.
  final ShiftNotificationResult? notification;
}

/// What the notification counts, taken from the shipments on this device.
final shiftSummaryProvider = Provider((ref) {
  final views = ref.watch(shipmentsProvider).value ?? const [];
  return ShiftSummary(
    activeDeliveries: views
        .where(
          (view) =>
              view.shipment.status != ShipmentStatus.created &&
              !view.shipment.status.isTerminal,
        )
        .length,
    waitingChanges: ref.watch(queueProvider).value?.length ?? 0,
  );
});

final shiftProvider = NotifierProvider<ShiftController, ShiftState>(
  ShiftController.new,
);

class ShiftController extends Notifier<ShiftState> {
  ShiftStatusNotifier get _notifier => ref.read(shiftStatusNotifierProvider);

  @override
  ShiftState build() {
    // A new user, or none, is never on the previous user's shift. This also
    // clears a notification left behind when the app was killed.
    ref.watch(currentUserProvider);
    unawaited(ref.watch(shiftStatusNotifierProvider).hide());
    ref.listen(shiftSummaryProvider, (_, summary) {
      if (state.onShift &&
          state.notification == ShiftNotificationResult.shown) {
        unawaited(_notifier.show(summary));
      }
    });
    return const ShiftState();
  }

  Future<void> start() async {
    state = const ShiftState(onShift: true);
    final result = await _notifier.show(ref.read(shiftSummaryProvider));
    if (ref.mounted && state.onShift) {
      state = ShiftState(onShift: true, notification: result);
    }
  }

  Future<void> end() async {
    state = const ShiftState();
    await _notifier.hide();
  }
}
