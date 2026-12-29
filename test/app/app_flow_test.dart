import 'package:courierflow_mobile/app/providers.dart';
import 'package:courierflow_mobile/features/auth/domain/user.dart';
import 'package:courierflow_mobile/features/shift/data/shift_status_notifier.dart';
import 'package:courierflow_mobile/features/shipments/domain/shipment_status.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';

void main() {
  setUpAll(loadAppFonts);

  testWidgets('a courier picks up offline and it is sent on reconnect', (
    tester,
  ) async {
    final app = AppHarness(tester);
    await app.start();
    await app.signInAs(UserRole.courier);
    expect(find.text('Your deliveries'), findsOneWidget);
    expect(find.byKey(const Key('shipments.create')), findsNothing);

    await app.tapTab('Account');
    await app.tapKey('demo.offline');
    await app.tapTab('Shipments');
    expect(find.textContaining('You are offline'), findsOneWidget);

    await app.openShipmentTo('Adama');
    await app.tapKey('action.picked_up');
    await app.tapKey('transition.submit');
    expect(find.text('1 change on this phone, waiting to be sent.'), findsOne);
    expect(find.text('Only on this phone so far'), findsOneWidget);
    // The next step is offered right away, without waiting for the server.
    expect(find.byKey(const Key('action.in_transit')), findsOneWidget);

    final onServer = app.adapter.backend.shipments.singleWhere(
      (shipment) => shipment.destinationCity == 'Adama',
    );
    expect(onServer.status, ShipmentStatus.assigned);

    await app.tapTab('Account');
    expect(find.text('Status change to picked up'), findsOneWidget);
    await app.tapKey('demo.offline');
    expect(find.text('Everything has been sent.'), findsOneWidget);
    await app.tapTab('Shipments');
    expect(find.text('Only on this phone so far'), findsNothing);
    expect(
      app.adapter.backend.shipments
          .singleWhere((shipment) => shipment.id == onServer.id)
          .status,
      ShipmentStatus.pickedUp,
    );
    await app.stop();
  });

  testWidgets('a failed delivery needs a reason', (tester) async {
    final app = AppHarness(tester);
    await app.start();
    await app.signInAs(UserRole.courier);
    await app.openShipmentTo('Hawassa');
    await app.tapKey('action.failed_delivery');
    await app.tapKey('transition.submit');
    expect(
      find.text('Say why the parcel could not be delivered'),
      findsOneWidget,
    );

    await app.enter('transition.note', 'Nobody at the address.');
    await app.tapKey('transition.submit');
    expect(find.text('Nobody at the address.'), findsOneWidget);
    expect(find.byKey(const Key('action.in_transit')), findsOneWidget);
    await app.stop();
  });

  testWidgets('a customer registers a shipment offline and follows it', (
    tester,
  ) async {
    final app = AppHarness(tester);
    await app.start();
    await app.signInAs(UserRole.customer);
    app.adapter.offline = true;

    await app.tapKey('shipments.create');
    await app.tapKey('create.submit');
    expect(find.text('Enter at least 2 characters'), findsWidgets);

    await app.enter('create.origin', 'Addis Ababa');
    await app.enter('create.destination', 'Mekelle');
    await app.enter('create.recipient', 'Sample Recipient');
    await app.enter('create.phone', '+000 555 0199');
    await app.enter('create.weight', '1,5');
    await app.tapKey('create.express');
    await app.tapKey('create.submit');
    expect(find.text('New shipment'), findsOneWidget);
    expect(find.text('1.5 kg'), findsOneWidget);
    expect(find.text('Due in 24 h'), findsOneWidget);

    app.adapter.offline = false;
    await app.sync();

    // The same screen now shows the number the server gave it.
    expect(find.textContaining(RegExp(r'^CF-261229-')), findsOneWidget);
    expect(find.textContaining('waiting to be sent'), findsNothing);
    await app.stop();
  });

  testWidgets('a refused change can be discarded', (tester) async {
    final app = AppHarness(tester);
    await app.start();
    await app.signInAs(UserRole.courier);
    await app.openShipmentTo('Adama');
    app.adapter.offline = true;
    await app.tapKey('action.picked_up');
    await app.tapKey('transition.submit');

    final backend = app.adapter.backend;
    final shipment = backend.shipments.singleWhere(
      (shipment) => shipment.destinationCity == 'Adama',
    );
    backend.moveShipment(
      shipment.id,
      ShipmentStatus.cancelled,
      actor: app.container.read(currentUserProvider)!,
    );
    app.adapter.offline = false;
    await app.sync();

    expect(find.textContaining('The server refused a change'), findsOneWidget);
    expect(find.byKey(const Key('action.in_transit')), findsNothing);
    await app.tapKey('rejected.discard');
    expect(find.textContaining('The server refused a change'), findsNothing);
    expect(find.text('Cancelled'), findsWidgets);
    await app.stop();
  });

  testWidgets('only operations staff get the assistant', (tester) async {
    final app = AppHarness(tester);
    await app.start();
    await app.signInAs(UserRole.customer);
    expect(find.text('Assistant'), findsNothing);
    await app.tapTab('Account');
    await app.tapKey('account.signOut');

    await app.signInAs(UserRole.dispatcher);
    await app.tapTab('Assistant');
    await app.tap(
      find.text('What happens after two failed delivery attempts?'),
    );

    expect(find.textContaining('hold the parcel'), findsOneWidget);
    expect(find.textContaining('**'), findsNothing);
    expect(find.textContaining('[1] Standard Operating'), findsOneWidget);
    await app.stop();
  });

  testWidgets('signing out warns about changes that would be lost', (
    tester,
  ) async {
    final app = AppHarness(tester);
    await app.start();
    await app.signInAs(UserRole.courier);
    await app.openShipmentTo('Adama');
    app.adapter.offline = true;
    await app.tapKey('action.picked_up');
    await app.tapKey('transition.submit');

    await app.tapTab('Account');
    await app.tapKey('account.signOut');
    expect(find.text('Sign out and lose changes?'), findsOneWidget);
    await app.tap(find.text('Stay signed in'));
    expect(app.container.read(currentUserProvider), isNotNull);

    final userId = app.container.read(currentUserProvider)!.id;
    await app.tapKey('account.signOut');
    await app.tapKey('account.confirmSignOut');
    expect(find.text('Sign in to CourierFlow'), findsOneWidget);
    expect(find.textContaining('Your session has ended'), findsNothing);
    final store = app.container.read(shipmentStoreProvider);
    expect(await app.settle(store.read(userId)), isEmpty);
    expect(await app.settle(store.operations(userId)), isEmpty);
    await app.stop();
  });

  testWidgets('an ended session says so and keeps the queue', (tester) async {
    final app = AppHarness(tester);
    await app.start();
    await app.signInAs(UserRole.courier);
    await app.openShipmentTo('Adama');
    app.adapter.offline = true;
    await app.tapKey('action.picked_up');
    await app.tapKey('transition.submit');

    // Another device used the refresh token, so the server drops the session.
    final sessions = app.container.read(sessionStoreProvider);
    app.adapter.backend
      ..handle(
        method: 'POST',
        path: '/api/v1/auth/logout',
        body: {'refresh_token': sessions.current!.refreshToken},
      )
      ..expireAccessTokens();
    app.adapter.offline = false;
    await app.sync();

    expect(find.textContaining('Your session has ended'), findsOneWidget);
    await app.enter('auth.email', 'courier@example.com');
    await app.enter('auth.password', 'demo-password');
    await app.tapKey('auth.submit');
    expect(
      app.adapter.backend.shipments
          .singleWhere((shipment) => shipment.destinationCity == 'Adama')
          .status,
      ShipmentStatus.pickedUp,
    );
    await app.stop();
  });

  testWidgets('anyone can track a parcel without personal data', (
    tester,
  ) async {
    final app = AppHarness(tester);
    await app.start();
    final shipment = app.adapter.backend.shipments.singleWhere(
      (shipment) => shipment.destinationCity == 'Hawassa',
    );
    await app.tapKey('auth.track');
    await app.enter('track.number', 'CF-1');
    await app.tapKey('track.submit');
    expect(find.textContaining('Enter the full number'), findsOneWidget);

    await app.enter('track.number', shipment.trackingNumber!.toLowerCase());
    await app.tapKey('track.submit');
    expect(find.text('Hawassa'), findsOneWidget);
    expect(find.text(shipment.recipientName), findsNothing);
    expect(find.text('Left the Mojo hub.'), findsNothing);
    await app.stop();
  });

  testWidgets('a shift shows counts, and ends on sign-out', (tester) async {
    final app = AppHarness(tester);
    await app.start();
    await app.signInAs(UserRole.courier);
    await app.tapTab('Account');
    await app.tapKey('account.shift');
    expect(
      app.shift.shown,
      const ShiftSummary(activeDeliveries: 3, waitingChanges: 0),
    );

    app.adapter.offline = true;
    await app.tapTab('Shipments');
    await app.openShipmentTo('Adama');
    await app.tapKey('action.picked_up');
    await app.tapKey('transition.submit');
    expect(
      app.shift.shown,
      const ShiftSummary(activeDeliveries: 3, waitingChanges: 1),
    );

    await app.settle(app.container.read(authStateProvider.notifier).signOut());
    expect(app.shift.shown, isNull);
    await app.stop();
  });

  testWidgets('a shift goes on when notifications are refused', (tester) async {
    final app = AppHarness(tester)..shift.allowed = false;
    await app.start();
    await app.signInAs(UserRole.courier);
    await app.tapTab('Account');
    await app.tapKey('account.shift');
    expect(find.textContaining('Notifications are off'), findsOneWidget);
    final shift = tester.widget<SwitchListTile>(
      find.byKey(const Key('account.shift')),
    );
    expect(shift.value, isTrue);
    await app.stop();
  });
}
