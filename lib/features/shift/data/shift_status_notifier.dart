import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Counts shown while a courier is on shift. Never names, addresses or tracking
/// numbers: the notification is readable on a locked screen.
class ShiftSummary {
  const ShiftSummary({
    required this.activeDeliveries,
    required this.waitingChanges,
  });

  final int activeDeliveries;
  final int waitingChanges;

  @override
  bool operator ==(Object other) =>
      other is ShiftSummary &&
      other.activeDeliveries == activeDeliveries &&
      other.waitingChanges == waitingChanges;

  @override
  int get hashCode => Object.hash(activeDeliveries, waitingChanges);

  @override
  String toString() =>
      'ShiftSummary(active: $activeDeliveries, waiting: $waitingChanges)';
}

enum ShiftNotificationResult { shown, permissionDenied, unavailable }

/// Shows an ongoing shift status outside the app, where the platform can.
abstract interface class ShiftStatusNotifier {
  bool get isSupported;

  /// Shows or updates the status, asking for permission when needed.
  Future<ShiftNotificationResult> show(ShiftSummary summary);

  Future<void> hide();
}

/// Talks to `ShiftStatusChannel.kt`. iOS has no counterpart yet.
class MethodChannelShiftStatusNotifier implements ShiftStatusNotifier {
  const MethodChannelShiftStatusNotifier();

  @visibleForTesting
  static const channel = MethodChannel('dev.muhidinnasir.courierflow/shift');

  @override
  bool get isSupported => defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<ShiftNotificationResult> show(ShiftSummary summary) async {
    if (!isSupported) return ShiftNotificationResult.unavailable;
    try {
      final shown = await channel.invokeMethod<bool>('show', {
        'activeDeliveries': summary.activeDeliveries,
        'waitingChanges': summary.waitingChanges,
      });
      return shown ?? false
          ? ShiftNotificationResult.shown
          : ShiftNotificationResult.permissionDenied;
    } on PlatformException {
      return ShiftNotificationResult.unavailable;
    } on MissingPluginException {
      return ShiftNotificationResult.unavailable;
    }
  }

  @override
  Future<void> hide() async {
    if (!isSupported) return;
    try {
      await channel.invokeMethod<void>('hide');
    } on PlatformException {
      // Nothing is showing, which is what was asked for.
    } on MissingPluginException {
      // The same, on a build without the Android host.
    }
  }
}
