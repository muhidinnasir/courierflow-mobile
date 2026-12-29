import 'package:courierflow_mobile/core/network/api_exception.dart';
import 'package:courierflow_mobile/features/auth/data/token_refresher.dart';
import 'package:courierflow_mobile/features/auth/domain/user.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/harness.dart';

void main() {
  late NetworkHarness harness;

  setUp(() async {
    harness = NetworkHarness();
    await harness.signInAs(UserRole.courier);
  });

  Future<Response<dynamic>> list() =>
      harness.clients.authenticated.get<dynamic>('/shipments');

  Matcher failsWith(String code) =>
      throwsA(isA<ApiException>().having((error) => error.code, 'code', code));

  test('concurrent 401s share one refresh and all succeed', () async {
    harness.backend.expireAccessTokens();

    final responses = await Future.wait([for (var i = 0; i < 8; i++) list()]);

    expect(responses.map((response) => response.statusCode), everyElement(200));
    expect(harness.countRequests('/auth/refresh'), 1);
    expect(harness.sessions.current, isNotNull);
  });

  test('the backend does punish two parallel refreshes', () async {
    // Guards the test above: without this it could pass on a lenient mock.
    final token = harness.sessions.current!.refreshToken;
    Future<Response<dynamic>> refresh() => harness.clients.public.post<dynamic>(
      '/auth/refresh',
      data: {'refresh_token': token},
    );
    await refresh();
    await expectLater(mapApiErrors(refresh), failsWith('REFRESH_TOKEN_REUSED'));
  });

  test('a late 401 reuses the pair another request already rotated', () async {
    final oldToken = harness.sessions.current!.accessToken;
    harness.backend.expireAccessTokens();
    await list();
    final rotated = harness.sessions.current!;

    final session = await TokenRefresher(
      dio: harness.clients.public,
      sessions: harness.sessions,
    ).refresh(rejectedToken: oldToken);

    expect(session.accessToken, rotated.accessToken);
    expect(harness.countRequests('/auth/refresh'), 1);
  });

  test('the retry keeps the body and headers of the first attempt', () async {
    await harness.signInAs(UserRole.customer);
    harness.backend.expireAccessTokens();

    await harness.clients.authenticated.post<dynamic>(
      '/shipments',
      data: {
        'origin_city': 'Addis Ababa',
        'destination_city': 'Mekelle',
        'recipient_name': 'Sample',
        'recipient_phone': '+000 555 0199',
        'package_weight_kg': 1,
        'declared_value_usd': 0,
        'priority': 'standard',
      },
      options: Options(headers: {'Idempotency-Key': 'key-1'}),
    );

    final attempts = harness.adapter.requests
        .where((request) => request.uri.path.endsWith('/shipments'))
        .toList();
    expect(attempts, hasLength(2));
    expect(attempts.last.headers['Idempotency-Key'], 'key-1');
    expect(
      attempts.last.headers['X-Request-ID'],
      attempts.first.headers['X-Request-ID'],
    );
  });

  test('losing the network during a refresh keeps the session', () async {
    harness.backend.expireAccessTokens();
    harness.adapter.loseResponse = (options) => options.path == '/auth/refresh';

    await expectLater(mapApiErrors(list), failsWith('NETWORK_UNAVAILABLE'));

    expect(harness.sessions.current, isNotNull);
    expect(harness.store.values, isNotEmpty);
  });

  test('a refused refresh token ends the session', () async {
    final token = harness.sessions.current!.refreshToken;
    await harness.clients.public.post<dynamic>(
      '/auth/logout',
      data: {'refresh_token': token},
    );
    harness.backend.expireAccessTokens();

    await expectLater(mapApiErrors(list), failsWith('SESSION_EXPIRED'));

    expect(harness.sessions.current, isNull);
    expect(harness.store.values, isEmpty);
  });

  test('signing out during a refresh does not sign back in', () async {
    harness.backend.expireAccessTokens();
    final request = mapApiErrors(list);
    final expectation = expectLater(request, failsWith('SESSION_EXPIRED'));
    while (harness.countRequests('/auth/refresh') == 0) {
      await Future<void>.delayed(Duration.zero);
    }
    await harness.sessions.clear();
    await expectation;

    expect(harness.sessions.current, isNull);
    expect(harness.store.values, isEmpty);
    expect(harness.countRequests('/auth/logout'), 1);
  });

  test(
    'a request that still fails after the refresh is not repeated',
    () async {
      harness.backend.expireAccessTokens();
      harness.adapter.loseResponse = (options) {
        harness.backend.expireAccessTokens();
        return false;
      };
      await expectLater(mapApiErrors(list), failsWith('TOKEN_EXPIRED'));
      expect(harness.countRequests('/shipments'), 2);
    },
  );
}
