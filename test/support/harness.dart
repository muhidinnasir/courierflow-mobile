import 'package:courierflow_mobile/core/network/api_clients.dart';
import 'package:courierflow_mobile/core/storage/secure_store.dart';
import 'package:courierflow_mobile/features/auth/data/auth_repository.dart';
import 'package:courierflow_mobile/features/auth/data/session_store.dart';
import 'package:courierflow_mobile/features/auth/domain/user.dart';
import 'package:courierflow_mobile/mock/mock_backend.dart';
import 'package:courierflow_mobile/mock/mock_http_adapter.dart';
import 'package:courierflow_mobile/mock/mock_seed.dart';

/// The app's real network stack on top of the in-memory backend.
class NetworkHarness {
  NetworkHarness({MockBackend? backend})
    : adapter = MockHttpAdapter(backend ?? seededMockBackend()) {
    sessions = SessionStore(store);
    clients = ApiClients(
      baseUrl: 'http://mock.local',
      sessions: sessions,
      adapter: adapter,
    );
    auth = AuthRepository(publicDio: clients.public, sessions: sessions);
  }

  final MockHttpAdapter adapter;
  final MemorySecureStore store = MemorySecureStore();
  late final SessionStore sessions;
  late final ApiClients clients;
  late final AuthRepository auth;

  MockBackend get backend => adapter.backend;

  Future<User> signInAs(UserRole role) async {
    final session = await auth.signIn(
      email: demoAccounts[role]!,
      password: MockBackend.demoPassword,
    );
    return session.user;
  }

  int countRequests(String path) => adapter.requests
      .where((request) => request.uri.path == '/api/v1$path')
      .length;
}
