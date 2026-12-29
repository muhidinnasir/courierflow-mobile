import 'package:courierflow_mobile/features/auth/domain/user.dart';
import 'package:courierflow_mobile/mock/mock_backend.dart';
import 'package:courierflow_mobile/mock/mock_seed.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late MockBackend backend;

  setUp(() => backend = seededMockBackend());

  Map<String, dynamic> json(MockResponse response) =>
      response.body! as Map<String, dynamic>;

  String code(MockResponse response) =>
      (json(response)['error'] as Map<String, dynamic>)['code'] as String;

  Map<String, dynamic> login(UserRole role) => json(
    backend.handle(
      method: 'POST',
      path: '/api/v1/auth/login',
      body: {'email': demoAccounts[role], 'password': MockBackend.demoPassword},
    ),
  );

  MockResponse refresh(Object? token) => backend.handle(
    method: 'POST',
    path: '/api/v1/auth/refresh',
    body: {'refresh_token': token},
  );

  MockResponse as(
    UserRole role,
    String method,
    String path, {
    Map<String, dynamic> body = const {},
    Map<String, String> headers = const {},
  }) => backend.handle(
    method: method,
    path: '/api/v1/$path',
    body: body,
    headers: {
      'authorization': 'Bearer ${login(role)['access_token']}',
      ...headers,
    },
  );

  const draft = {
    'origin_city': 'Addis Ababa',
    'destination_city': 'Mekelle',
    'recipient_name': 'Sample',
    'recipient_phone': '+000 555 0199',
    'package_weight_kg': 1,
    'declared_value_usd': 0,
    'priority': 'standard',
  };

  test('reusing a rotated refresh token revokes the whole family', () {
    final first = login(UserRole.courier)['refresh_token'];
    final second = json(refresh(first))['refresh_token'];

    expect(code(refresh(first)), 'REFRESH_TOKEN_REUSED');
    expect(refresh(second).statusCode, 401);
  });

  test('replays a create with the same key, and rejects a changed one', () {
    const headers = {'idempotency-key': 'key-1'};
    MockResponse create(Map<String, dynamic> body) => as(
      UserRole.customer,
      'POST',
      'shipments',
      body: body,
      headers: headers,
    );

    final first = create(draft);
    final second = create(draft);
    expect(json(second)['id'], json(first)['id']);
    expect(second.headers['x-idempotent-replay'], 'true');
    expect(
      code(create({...draft, 'destination_city': 'Axum'})),
      'IDEMPOTENCY_KEY_CONFLICT',
    );
  });

  test('scopes shipments by role', () {
    int total(UserRole role) =>
        json(as(role, 'GET', 'shipments'))['total'] as int;
    expect(total(UserRole.dispatcher), backend.shipments.length);
    expect(total(UserRole.courier), backend.shipments.length - 1);
    expect(
      code(as(UserRole.courier, 'POST', 'shipments', body: draft)),
      'FORBIDDEN',
    );
  });

  test('public tracking carries no recipient details', () {
    final shipment = backend.shipments.first;
    final response = backend.handle(
      method: 'GET',
      path: '/api/v1/tracking/${shipment.trackingNumber}',
    );
    expect(response.statusCode, 200);
    expect('${response.body}', isNot(contains(shipment.recipientName)));
    expect('${response.body}', isNot(contains(shipment.recipientPhone)));
  });

  test('tracking numbers have the format the API issues', () {
    for (final shipment in backend.shipments) {
      expect(
        shipment.trackingNumber,
        matches(RegExp(r'^CF-\d{6}-[0-9A-F]{8}$')),
      );
    }
  });
}
