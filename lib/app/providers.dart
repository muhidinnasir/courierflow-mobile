import 'dart:async';

import 'package:drift/drift.dart' show QueryExecutor;
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config/app_config.dart';
import '../core/database/app_database.dart';
import '../core/database/encrypted_database.dart';
import '../core/network/api_clients.dart';
import '../core/network/connectivity_monitor.dart';
import '../core/storage/secure_store.dart';
import '../features/assistant/data/assistant_repository.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/auth/data/session_store.dart';
import '../features/auth/domain/user.dart';
import '../features/shift/data/shift_status_notifier.dart';
import '../features/shipments/data/shipment_api.dart';
import '../features/shipments/data/shipment_repository.dart';
import '../features/shipments/domain/shipment_view.dart';
import '../features/shipments/sync/shipment_store.dart';
import '../features/shipments/sync/sync_engine.dart';
import '../features/tracking/data/tracking_repository.dart';
import '../mock/mock_http_adapter.dart';
import '../mock/mock_seed.dart';

// Infrastructure -----------------------------------------------------------

final appConfigProvider = Provider((ref) => AppConfig.fromEnvironment());

final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// The in-memory API of demo mode, or null when a real one is used.
final mockAdapterProvider = Provider<MockHttpAdapter?>((ref) {
  if (!ref.watch(appConfigProvider).useMockData) return null;
  return MockHttpAdapter(
    seededMockBackend(now: ref.watch(clockProvider)),
    latency: const Duration(milliseconds: 250),
    tokenDelay: const Duration(milliseconds: 30),
  );
});

final _isDemoProvider = Provider(
  (ref) => ref.watch(mockAdapterProvider) != null,
);

/// Demo data starts over with every launch, so nothing of it is written.
final secureStoreProvider = Provider<SecureStore>(
  (ref) => ref.watch(_isDemoProvider)
      ? MemorySecureStore()
      : const PlatformSecureStore(),
);

final databaseExecutorProvider = Provider<QueryExecutor>(
  (ref) => ref.watch(_isDemoProvider)
      ? NativeDatabase.memory()
      : openEncryptedDatabase(ref.watch(secureStoreProvider)),
);

final databaseProvider = Provider((ref) {
  final database = AppDatabase(ref.watch(databaseExecutorProvider));
  ref.onDispose(database.close);
  return database;
});

final connectivityProvider = Provider<ConnectivityMonitor>(
  (ref) => ref.watch(_isDemoProvider)
      ? const SilentConnectivityMonitor()
      : const PlatformConnectivityMonitor(),
);

final apiClientsProvider = Provider((ref) {
  final clients = ApiClients(
    baseUrl: ref.watch(_isDemoProvider)
        ? 'http://mock.local'
        : ref.watch(appConfigProvider).apiBaseUrl,
    sessions: ref.watch(sessionStoreProvider),
    adapter: ref.watch(mockAdapterProvider),
  );
  ref.onDispose(clients.close);
  return clients;
});

// Session ------------------------------------------------------------------

final sessionStoreProvider = Provider((ref) {
  final store = SessionStore(ref.watch(secureStoreProvider));
  ref.onDispose(store.dispose);
  return store;
});

final authRepositoryProvider = Provider(
  (ref) => AuthRepository(
    publicDio: ref.watch(apiClientsProvider).public,
    sessions: ref.watch(sessionStoreProvider),
  ),
);

class AuthState {
  const AuthState({this.user, this.expired = false});

  final User? user;

  /// The server ended the session, as opposed to the user signing out.
  final bool expired;
}

final authStateProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

class AuthController extends Notifier<AuthState> {
  bool _signingOut = false;

  @override
  AuthState build() {
    final sessions = ref.watch(sessionStoreProvider);
    final subscription = sessions.changes.listen((session) {
      // Token rotation changes the session several times an hour. Only a
      // different user is news to the rest of the app.
      if (session?.user.id == state.user?.id) return;
      state = AuthState(
        user: session?.user,
        expired: session == null && !_signingOut,
      );
    });
    ref.onDispose(subscription.cancel);
    return AuthState(user: sessions.current?.user);
  }

  /// Signs out and removes this user's shipments and queue from the device.
  Future<void> signOut() async {
    final user = state.user;
    if (user == null) return;
    _signingOut = true;
    try {
      await ref.read(authRepositoryProvider).signOut();
      await ref.read(shipmentStoreProvider).deleteOwner(user.id);
    } finally {
      _signingOut = false;
    }
  }
}

/// The signed-in user. Only read below the router's sign-in guard.
final currentUserProvider = Provider<User?>(
  (ref) => ref.watch(authStateProvider.select((state) => state.user)),
);

// Shipments ----------------------------------------------------------------

final shipmentStoreProvider = Provider(
  (ref) => ShipmentStore(ref.watch(databaseProvider)),
);

final syncEngineProvider = Provider((ref) {
  final engine = SyncEngine(
    api: ShipmentApi(ref.watch(apiClientsProvider).authenticated),
    store: ref.watch(shipmentStoreProvider),
    sessions: ref.watch(sessionStoreProvider),
  );
  ref.onDispose(engine.dispose);
  return engine;
});

final shipmentRepositoryProvider = Provider<ShipmentRepository?>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return null;
  return ShipmentRepository(
    user: user,
    store: ref.watch(shipmentStoreProvider),
    engine: ref.watch(syncEngineProvider),
    now: ref.watch(clockProvider),
  );
});

final shipmentsProvider = StreamProvider<List<ShipmentView>>(
  (ref) =>
      ref.watch(shipmentRepositoryProvider)?.watchShipments() ??
      const Stream.empty(),
);

final queueProvider = StreamProvider<List<PendingOperation>>(
  (ref) =>
      ref.watch(shipmentRepositoryProvider)?.watchQueue() ??
      const Stream.empty(),
);

final syncStatusProvider = NotifierProvider<SyncStatusController, SyncStatus>(
  SyncStatusController.new,
);

class SyncStatusController extends Notifier<SyncStatus> {
  @override
  SyncStatus build() {
    final status = ref.watch(syncEngineProvider).status;
    void update() => state = status.value;
    status.addListener(update);
    ref.onDispose(() => status.removeListener(update));
    return status.value;
  }
}

/// Decides when to sync: on sign-in, on return to the app and when a network
/// comes back. Changes and failed attempts trigger their own.
final syncCoordinatorProvider = Provider<void>((ref) {
  final engine = ref.watch(syncEngineProvider);
  ref.listen(currentUserProvider, (_, user) {
    engine.reset();
    if (user != null) unawaited(engine.sync());
  }, fireImmediately: true);

  final lifecycle = AppLifecycleListener(
    onResume: () => unawaited(engine.sync()),
  );
  final reconnected = ref
      .watch(connectivityProvider)
      .onReconnected
      .listen((_) => unawaited(engine.sync()));
  ref
    ..onDispose(lifecycle.dispose)
    ..onDispose(reconnected.cancel);
});

// Other features -----------------------------------------------------------

final trackingRepositoryProvider = Provider(
  (ref) => TrackingRepository(ref.watch(apiClientsProvider).public),
);

final assistantRepositoryProvider = Provider(
  (ref) => AssistantRepository(ref.watch(apiClientsProvider).authenticated),
);

final shiftStatusNotifierProvider = Provider<ShiftStatusNotifier>(
  (ref) => const MethodChannelShiftStatusNotifier(),
);
