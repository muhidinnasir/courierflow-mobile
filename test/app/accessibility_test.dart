import 'package:courierflow_mobile/features/auth/domain/user.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';

/// Visits every screen and calls [check] on each.
Future<void> visitScreens(
  AppHarness app,
  Future<void> Function(String screen) check,
) async {
  await check('sign in');
  await app.tapKey('auth.track');
  await app.enter(
    'track.number',
    app.adapter.backend.shipments.last.trackingNumber!,
  );
  await app.tapKey('track.submit');
  await check('tracking');
  await app.tester.pageBack();
  await app.tester.pumpAndSettle();

  await app.signInAs(UserRole.courier);
  await check('courier list');
  await app.openShipmentTo('Hawassa');
  await check('detail');
  app.adapter.offline = true;
  await app.tapKey('action.failed_delivery');
  await check('transition sheet');
  await app.enter('transition.note', 'Nobody at the address.');
  await app.tapKey('transition.submit');
  await check('detail with a waiting change');
  await app.tapTab('Account');
  await check('account');
  await app.tapKey('account.signOut');
  await app.tapKey('account.confirmSignOut');
  app.adapter.offline = false;

  await app.signInAs(UserRole.dispatcher);
  await check('dispatcher list');
  await app.tapKey('shipments.create');
  await check('create');
  await app.tapTab('Assistant');
  await check('assistant');
  await app.tap(find.text('When do I escalate a late shipment?'));
  await check('answer');
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('has large, labelled tap targets', (tester) async {
    final semantics = tester.ensureSemantics();
    final app = AppHarness(tester);
    await app.start();
    await visitScreens(app, (screen) async {
      for (final guideline in [
        androidTapTargetGuideline,
        labeledTapTargetGuideline,
      ]) {
        await expectLater(tester, meetsGuideline(guideline), reason: screen);
      }
    });
    await app.stop();
    semantics.dispose();
  });

  for (final brightness in Brightness.values) {
    testWidgets('has readable contrast in ${brightness.name} mode', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final app = AppHarness(tester);
      // The guideline reads colours from rendered pixels. At normal size, thin
      // strokes are blended with the background on some platforms, so none of
      // their pixels has the text's own colour. The limit stays the same.
      await app.start(
        brightness: brightness,
        size: const Size(800, 1600),
        textScale: 2,
      );
      await visitScreens(app, (screen) async {
        await expectLater(
          tester,
          meetsGuideline(textContrastGuideline),
          reason: screen,
        );
      });
      await app.stop();
      semantics.dispose();
    });
  }

  testWidgets('fits a small phone at twice the text size', (tester) async {
    final app = AppHarness(tester);
    await app.start(size: const Size(360, 640), textScale: 2);
    await visitScreens(app, (screen) async {
      expect(tester.takeException(), isNull, reason: screen);
    });
    await app.stop();
  });
}
