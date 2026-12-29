@Tags(['live'])
library;

import 'dart:io';

import 'package:courierflow_mobile/core/database/app_database.dart';
import 'package:courierflow_mobile/core/network/api_clients.dart';
import 'package:courierflow_mobile/core/storage/secure_store.dart';
import 'package:courierflow_mobile/features/assistant/data/assistant_repository.dart';
import 'package:courierflow_mobile/features/assistant/domain/assistant_event.dart';
import 'package:courierflow_mobile/features/auth/data/auth_repository.dart';
import 'package:courierflow_mobile/features/auth/data/session_store.dart';
import 'package:courierflow_mobile/features/auth/domain/session.dart';
import 'package:courierflow_mobile/features/auth/domain/user.dart';
import 'package:courierflow_mobile/features/shipments/data/shipment_api.dart';
import 'package:courierflow_mobile/features/shipments/data/shipment_repository.dart';
import 'package:courierflow_mobile/features/shipments/domain/shipment.dart';
import 'package:courierflow_mobile/features/shipments/domain/shipment_status.dart';
import 'package:courierflow_mobile/features/shipments/domain/shipment_view.dart';
import 'package:courierflow_mobile/features/shipments/sync/shipment_store.dart';
import 'package:courierflow_mobile/features/shipments/sync/sync_engine.dart';
import 'package:courierflow_mobile/features/tracking/data/tracking_repository.dart';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

final _baseUrl =
    Platform.environment['COURIERFLOW_API_URL'] ?? 'http://127.0.0.1:8000';
final _password = Platform.environment['LIVE_TEST_PASSWORD'] ?? '';

/// One person's phone, connected to the real API.
class _Phone {
  _Phone() {
    clients = ApiClients(baseUrl: _baseUrl, sessions: sessions);
    engine = SyncEngine(
      api: ShipmentApi(clients.authenticated),
      store: store,
      sessions: sessions,
      firstRetry: const Duration(hours: 1),
    );
  }

  final sessions = SessionStore(MemorySecureStore());
  final database = AppDatabase(NativeDatabase.memory());
  late final store = ShipmentStore(database);
  late final ApiClients clients;
  late final SyncEngine engine;
  late final User user;
  late final repository = ShipmentRepository(
    user: user,
    store: store,
    engine: engine,
  );

  AuthRepository get auth =>
      AuthRepository(publicDio: clients.public, sessions: sessions);

  Future<void> signIn(UserRole role) async {
    final email = '${role.name}@example.com';
    user = (await auth.signIn(email: email, password: _password)).user;
  }

  Future<ShipmentView> view(String id) async =>
      (await store.read(user.id)).singleWhere((view) => view.matches(id));

  Future<void> move(String id, ShipmentStatus status, {String? note}) async {
    await repository.transition(
      (await view(id)).shipment,
      TransitionRequest(status: status, note: note),
    );
    await engine.sync();
  }

  Future<void> close() async {
    engine.dispose();
    clients.close();
    await database.close();
  }
}

/// Lets a change reach the server and then loses the answer, once.
class _LoseAnswer extends Interceptor {
  _LoseAnswer(this.suffix);

  final String suffix;
  bool _done = false;

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    final request = response.requestOptions;
    if (_done || request.method != 'POST' || !request.path.endsWith(suffix)) {
      return handler.next(response);
    }
    _done = true;
    handler.reject(
      DioException.connectionError(
        requestOptions: request,
        reason: 'answer lost on purpose',
      ),
    );
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late _Phone customer;
  late _Phone courier;
  late _Phone dispatcher;

  setUpAll(() async {
    customer = _Phone();
    courier = _Phone();
    dispatcher = _Phone();
    await customer.signIn(UserRole.customer);
    await courier.signIn(UserRole.courier);
    await dispatcher.signIn(UserRole.dispatcher);
  });
  tearDownAll(() async {
    await customer.close();
    await courier.close();
    await dispatcher.close();
  });

  test('a parcel travels from registration to delivery', () async {
    // The server registers the parcel, but the phone never hears about it.
    customer.clients.authenticated.interceptors.add(_LoseAnswer('/shipments'));
    await customer.engine.sync();
    final before = (await customer.store.read(customer.user.id)).length;
    final localId = await customer.repository.create(
      const ShipmentDraft(
        originCity: 'Addis Ababa',
        destinationCity: 'Mekelle',
        recipientName: 'Sample Recipient',
        recipientPhone: '+000 555 0199',
        packageWeightKg: 1.5,
        priority: ShipmentPriority.express,
        notes: 'Live contract test',
      ),
    );
    await customer.engine.sync();
    await customer.engine.sync();

    final created = (await customer.view(localId)).shipment;
    expect(created.trackingNumber, startsWith('CF-'));
    expect(
      await customer.store.read(customer.user.id),
      hasLength(before + 1),
      reason: 'the retry must not register a second parcel',
    );

    await dispatcher.clients.authenticated.post<dynamic>(
      '/shipments/${created.id}/assign',
      data: {'courier_id': courier.user.id},
    );
    await courier.engine.sync();

    // The same loss for a status change, which has no idempotency key.
    courier.clients.authenticated.interceptors.add(_LoseAnswer('/transitions'));
    await courier.move(created.id, ShipmentStatus.pickedUp);
    await courier.engine.sync();
    expect(await courier.store.operations(courier.user.id), isEmpty);

    await courier.move(created.id, ShipmentStatus.inTransit);
    await courier.move(created.id, ShipmentStatus.failedDelivery, note: 'Shut');
    await courier.move(created.id, ShipmentStatus.inTransit);
    await courier.move(created.id, ShipmentStatus.delivered);

    final delivered = await courier.view(created.id);
    expect(delivered.syncState, SyncState.synced);
    expect(delivered.shipment.deliveredAt, isNotNull);
    expect(
      delivered.shipment.version,
      delivered.shipment.events.length,
      reason: 'recognising a lost answer relies on one version per event',
    );
    expect(delivered.shipment.events.map((event) => event.newStatus), [
      ShipmentStatus.created,
      ShipmentStatus.assigned,
      ShipmentStatus.pickedUp,
      ShipmentStatus.inTransit,
      ShipmentStatus.failedDelivery,
      ShipmentStatus.inTransit,
      ShipmentStatus.delivered,
    ]);

    final tracking = await TrackingRepository(
      customer.clients.public,
    ).track(created.trackingNumber!);
    expect(tracking.status, ShipmentStatus.delivered);
    expect(tracking.milestones, hasLength(7));
  });

  test('concurrent requests with a dead token share one refresh', () async {
    final phone = _Phone();
    addTearDown(phone.close);
    await phone.signIn(UserRole.courier);
    final session = phone.sessions.current!;
    await phone.sessions.save(
      Session(
        accessToken: 'not-a-token',
        refreshToken: session.refreshToken,
        user: session.user,
      ),
    );

    final responses = await Future.wait([
      for (var i = 0; i < 6; i++)
        phone.clients.authenticated.get<dynamic>('/shipments'),
    ]);

    expect(responses.map((response) => response.statusCode), everyElement(200));
    // The server would have revoked the family had it seen two refreshes.
    expect(phone.sessions.current, isNotNull);
    await phone.clients.public.post<dynamic>(
      '/auth/refresh',
      data: {'refresh_token': phone.sessions.current!.refreshToken},
    );
  });

  test('the assistant streams a sourced answer', () async {
    final events = await AssistantRepository(
      dispatcher.clients.authenticated,
    ).ask('What happens after two failed delivery attempts?').toList();
    expect(events.whereType<AssistantCitation>(), isNotEmpty);
    expect(events.whereType<AssistantToken>(), isNotEmpty);
    expect((events.last as AssistantDone).abstained, isFalse);
  });
}
