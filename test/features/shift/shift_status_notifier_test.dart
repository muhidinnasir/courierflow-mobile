import 'package:courierflow_mobile/features/shift/data/shift_status_notifier.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const notifier = MethodChannelShiftStatusNotifier();
  const channel = MethodChannelShiftStatusNotifier.channel;
  const summary = ShiftSummary(activeDeliveries: 3, waitingChanges: 1);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];

  void answer(Future<Object?> Function(MethodCall call) handler) =>
      messenger.setMockMethodCallHandler(channel, (call) {
        calls.add(call);
        return handler(call);
      });

  setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.android);
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(channel, null);
    calls.clear();
  });

  test('sends counts and nothing else', () async {
    answer((_) async => true);
    expect(await notifier.show(summary), ShiftNotificationResult.shown);
    expect(calls.single.method, 'show');
    expect(calls.single.arguments, {
      'activeDeliveries': 3,
      'waitingChanges': 1,
    });
  });

  test('reports a refused permission', () async {
    answer((_) async => false);
    expect(
      await notifier.show(summary),
      ShiftNotificationResult.permissionDenied,
    );
  });

  test('a platform failure never reaches the caller', () async {
    answer((_) => throw PlatformException(code: 'FAILED'));
    expect(await notifier.show(summary), ShiftNotificationResult.unavailable);
    await notifier.hide();
  });

  test('a missing host implementation is not an error', () async {
    expect(await notifier.show(summary), ShiftNotificationResult.unavailable);
    await notifier.hide();
  });

  test('is not called on a platform without it', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    answer((_) async => true);
    expect(await notifier.show(summary), ShiftNotificationResult.unavailable);
    await notifier.hide();
    expect(calls, isEmpty);
  });
}
