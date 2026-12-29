import 'package:courierflow_mobile/core/database/app_database.dart';
import 'package:courierflow_mobile/features/auth/domain/user.dart';
import 'package:courierflow_mobile/features/shipments/data/shipment_api.dart';
import 'package:courierflow_mobile/features/shipments/domain/shipment_status.dart';
import 'package:courierflow_mobile/features/shipments/domain/shipment_view.dart';
import 'package:courierflow_mobile/features/shipments/sync/sync_engine.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/shipments_harness.dart';

const _created = ShipmentStatus.created;
const _assigned = ShipmentStatus.assigned;
const _pickedUp = ShipmentStatus.pickedUp;
const _inTransit = ShipmentStatus.inTransit;
const _failed = ShipmentStatus.failedDelivery;
const _delivered = ShipmentStatus.delivered;
const _cancelled = ShipmentStatus.cancelled;

void main() {
  late ShipmentsHarness app;

  setUp(() => app = ShipmentsHarness());
  tearDown(() => app.dispose());

  void goOffline() => app.network.adapter.offline = true;
  void goOnline() => app.network.adapter.offline = false;

  /// Loses the response of the next request to a path ending in [suffix].
  void loseNextResponse(String suffix) {
    var lost = false;
    app.network.adapter.loseResponse = (options) {
      if (lost || !options.uri.path.endsWith(suffix)) return false;
      return lost = true;
    };
  }

  User userOnServer(String id) =>
      User(id: id, email: '', fullName: '', role: UserRole.dispatcher);

  group('creating', () {
    setUp(() => app.signInAs(UserRole.customer));

    test('offline, the shipment is visible and waiting', () async {
      goOffline();
      final id = await app.repository.create(sampleDraft);
      await app.engine.sync();

      final view = await app.view(id);
      expect(view.syncState, SyncState.pending);
      expect(view.shipment.trackingNumber, isNull);
      expect((await app.views).first.shipment.id, id);
      expect(app.engine.status.value.phase, SyncPhase.offline);
    });

    test('a lost response does not register the parcel twice', () async {
      final before = app.network.backend.shipments.length;
      loseNextResponse('/shipments');
      final id = await app.repository.create(sampleDraft);
      await app.engine.sync();
      expect(await app.queue, hasLength(1));
      expect(app.network.backend.shipments, hasLength(before + 1));

      await app.engine.sync();

      expect(await app.queue, isEmpty);
      expect(app.network.backend.shipments, hasLength(before + 1));
      final view = await app.view(id);
      expect(view.syncState, SyncState.synced);
      expect(view.shipment.trackingNumber, startsWith('CF-'));
    });

    test('a change queued on a local shipment follows its new ID', () async {
      goOffline();
      final id = await app.repository.create(sampleDraft);
      await app.move(id, _cancelled);
      expect((await app.view(id)).shipment.status, _cancelled);

      goOnline();
      await app.engine.sync();

      final view = await app.view(id);
      expect(await app.queue, isEmpty);
      expect(view.shipment.id, isNot(id));
      expect(app.onServer(view.shipment.id).status, _cancelled);
    });
  });

  group('changing status', () {
    setUp(() => app.signInAs(UserRole.courier));

    test('a whole route done offline is replayed in order', () async {
      final id = (await app.firstWith(_assigned)).shipment.id;
      goOffline();
      await app.move(id, _pickedUp);
      await app.move(id, _inTransit);
      await app.move(id, _delivered, note: 'Handed over.');

      final offline = await app.view(id);
      expect(offline.shipment.status, _delivered);
      expect(offline.waitingChanges, 3);
      expect(app.onServer(id).status, _assigned);

      goOnline();
      await app.engine.sync();

      expect(await app.queue, isEmpty);
      expect(app.onServer(id).events.map((event) => event.newStatus), [
        _created,
        _assigned,
        _pickedUp,
        _inTransit,
        _delivered,
      ]);
      expect((await app.view(id)).syncState, SyncState.synced);
    });

    test('a lost response is recognised instead of failing', () async {
      final id = (await app.firstWith(_assigned)).shipment.id;
      loseNextResponse('/transitions');
      await app.move(id, _pickedUp);
      await app.engine.sync();
      expect(app.onServer(id).status, _pickedUp);
      expect(await app.queue, hasLength(1));

      await app.engine.sync();

      expect(await app.queue, isEmpty);
      final view = await app.view(id);
      expect(view.syncState, SyncState.synced);
      expect(view.shipment.events, hasLength(3));
    });

    test('an earlier identical change is not mistaken for this one', () async {
      // This shipment has been in transit before, moved by the same courier.
      final id = (await app.firstWith(_failed)).shipment.id;
      goOffline();
      await app.move(id, _inTransit);
      await app.engine.sync();
      expect((await app.queue).single.attempts, greaterThan(0));

      goOnline();
      await app.engine.sync();

      expect(await app.queue, isEmpty);
      expect(app.onServer(id).status, _inTransit);
    });

    test('a refused change shows the server state and the reason', () async {
      final id = (await app.firstWith(_assigned)).shipment.id;
      goOffline();
      await app.move(id, _pickedUp);
      await app.move(id, _inTransit);
      app.network.backend.moveShipment(
        id,
        _cancelled,
        actor: userOnServer('dispatcher'),
      );
      goOnline();
      await app.engine.sync();

      final view = await app.view(id);
      expect(view.syncState, SyncState.rejected);
      expect(view.shipment.status, _cancelled);
      expect(view.error, contains('Cannot transition'));
      expect(view.waitingChanges, 2);

      await app.repository.discardRejected(id);
      expect(await app.queue, isEmpty);
      expect((await app.view(id)).syncState, SyncState.synced);
    });

    test('one refused shipment does not hold up the others', () async {
      final refused = (await app.firstWith(_assigned)).shipment.id;
      final fine = (await app.firstWith(_inTransit)).shipment.id;
      goOffline();
      await app.move(refused, _pickedUp);
      await app.move(fine, _delivered);
      app.network.backend.moveShipment(
        refused,
        _cancelled,
        actor: userOnServer('dispatcher'),
      );
      goOnline();
      await app.engine.sync();

      expect(app.onServer(fine).status, _delivered);
      expect((await app.queue).single.shipmentId, refused);
    });

    test('a server error keeps the change and lets others through', () async {
      final broken = (await app.firstWith(_assigned)).shipment.id;
      final fine = (await app.firstWith(_inTransit)).shipment.id;
      app.network.adapter.failWith = (options) =>
          options.method == 'POST' && options.uri.path.contains(broken)
          ? 500
          : null;
      await app.move(broken, _pickedUp);
      await app.move(fine, _delivered);
      await app.engine.sync();

      expect(app.onServer(fine).status, _delivered);
      expect((await app.queue).single.state, OperationState.pending);
      expect(app.engine.status.value.phase, SyncPhase.failed);

      app.network.adapter.failWith = null;
      await app.engine.sync();
      expect(app.onServer(broken).status, _pickedUp);
      expect(app.engine.status.value.phase, SyncPhase.idle);
    });

    test('refuses a change the role may not make, before queueing', () async {
      final shipment = (await app.firstWith(_assigned)).shipment;
      await expectLater(
        app.repository.transition(
          shipment,
          const TransitionRequest(status: _cancelled),
        ),
        throwsStateError,
      );
      expect(await app.queue, isEmpty);
    });
  });

  group('running', () {
    test('a change queued during a sync is sent by that sync', () async {
      await app.signInAs(UserRole.courier);
      final id = (await app.firstWith(_assigned)).shipment.id;
      final running = app.engine.sync();
      await app.move(id, _pickedUp);
      await running;
      expect(app.onServer(id).status, _pickedUp);
      expect(await app.queue, isEmpty);
    });

    test('a shipment given to someone else leaves the device', () async {
      await app.signInAs(UserRole.courier);
      final shipment = (await app.firstWith(_assigned)).shipment;
      app.network.backend.moveShipment(
        shipment.id,
        _assigned,
        actor: userOnServer('dispatcher'),
        courierId: 'someone-else',
      );
      await app.engine.sync();
      expect(
        (await app.views).where((view) => view.matches(shipment.id)),
        isEmpty,
      );
    });

    test('the queue outlives an expired session', () async {
      await app.signInAs(UserRole.courier);
      final id = (await app.firstWith(_assigned)).shipment.id;
      goOffline();
      await app.move(id, _pickedUp);
      await app.engine.sync();
      await app.network.sessions.clear();
      goOnline();

      await app.signInAs(UserRole.customer);
      expect(app.onServer(id).status, _assigned, reason: 'not theirs to send');

      await app.signInAs(UserRole.courier);
      expect(app.onServer(id).status, _pickedUp);
    });

    test('retries by itself once the connection is back', () async {
      await app.dispose();
      app = ShipmentsHarness(firstRetry: const Duration(milliseconds: 20));
      await app.signInAs(UserRole.courier);
      final id = (await app.firstWith(_assigned)).shipment.id;
      goOffline();
      await app.move(id, _pickedUp);
      await app.engine.sync();
      goOnline();

      await app.store
          .watchOperations(app.user.id)
          .firstWhere((queue) => queue.isEmpty)
          .timeout(const Duration(seconds: 5));
      expect(app.onServer(id).status, _pickedUp);
    });

    test('downloads every page', () async {
      await app.signInAs(UserRole.customer);
      final before = (await app.views).length;
      for (var i = 0; i < ShipmentApi.pageSize + 5; i++) {
        app.network.backend.addShipment(app.user, sampleDraft);
      }
      await app.engine.sync();
      expect(await app.views, hasLength(before + ShipmentApi.pageSize + 5));
    });
  });
}
