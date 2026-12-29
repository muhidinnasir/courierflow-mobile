import 'package:courierflow_mobile/app/app.dart';
import 'package:courierflow_mobile/app/providers.dart';
import 'package:courierflow_mobile/core/config/app_config.dart';
import 'package:courierflow_mobile/features/auth/domain/user.dart';
import 'package:courierflow_mobile/features/shift/data/shift_status_notifier.dart';
import 'package:courierflow_mobile/mock/mock_http_adapter.dart';
import 'package:courierflow_mobile/mock/mock_seed.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class FakeShiftStatusNotifier implements ShiftStatusNotifier {
  ShiftSummary? shown;
  bool allowed = true;

  @override
  bool get isSupported => true;

  @override
  Future<ShiftNotificationResult> show(ShiftSummary summary) async {
    if (!allowed) return ShiftNotificationResult.permissionDenied;
    shown = summary;
    return ShiftNotificationResult.shown;
  }

  @override
  Future<void> hide() async => shown = null;
}

/// The whole app in demo mode, without delays and at a fixed time.
class AppHarness {
  AppHarness(this.tester);

  static final now = DateTime.utc(2026, 12, 29, 12);

  final WidgetTester tester;
  final adapter = MockHttpAdapter(seededMockBackend(now: () => now));
  final shift = FakeShiftStatusNotifier();
  late final ProviderContainer container;

  Future<void> start({
    Size size = const Size(390, 844),
    double textScale = 1,
    Brightness brightness = Brightness.light,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher
      ..textScaleFactorTestValue = textScale
      ..platformBrightnessTestValue = brightness;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    // One database per test, each with its own in-memory executor.
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        appConfigProvider.overrideWithValue(
          const AppConfig(apiBaseUrl: '', useMockData: true),
        ),
        clockProvider.overrideWithValue(() => now),
        mockAdapterProvider.overrideWithValue(adapter),
        shiftStatusNotifierProvider.overrideWithValue(shift),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const CourierFlowApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Ends the app inside the test, so that no timer outlives it.
  Future<void> stop() async {
    await tester.pumpWidget(const SizedBox());
    container.dispose();
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> signInAs(UserRole role) async {
    await tap(find.byKey(Key('demo.${role.name}')));
  }

  Future<void> tap(Finder finder) async {
    if (finder.evaluate().isEmpty) {
      // Lists only build what is near the screen.
      await tester.scrollUntilVisible(
        finder,
        200,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  /// Waits for [future] while time moves on. Time stands still in a widget
  /// test, so awaiting a request directly would never return.
  Future<T> settle<T>(Future<T> future) async {
    await tester.pumpAndSettle();
    return future;
  }

  Future<void> sync() => settle(container.read(syncEngineProvider).sync());

  Future<void> tapKey(String key) => tap(find.byKey(Key(key)));

  Future<void> tapTab(String label) => tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
  );

  Future<void> enter(String key, String value) async {
    await tester.ensureVisible(find.byKey(Key(key)));
    await tester.enterText(find.byKey(Key(key)), value);
    await tester.pumpAndSettle();
  }

  Future<void> openShipmentTo(String city) => tap(find.text(city));
}

/// Without this, tests draw every glyph as a box and miss real overflows.
Future<void> loadAppFonts() async {
  const fonts = {
    'Bricolage Grotesque': 'assets/fonts/BricolageGrotesque.ttf',
    'Geist': 'assets/fonts/Geist.ttf',
  };
  for (final MapEntry(key: family, value: asset) in fonts.entries) {
    await (FontLoader(family)..addFont(rootBundle.load(asset))).load();
  }
}
