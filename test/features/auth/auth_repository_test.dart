import 'package:courierflow_mobile/core/network/api_exception.dart';
import 'package:courierflow_mobile/features/auth/data/session_store.dart';
import 'package:courierflow_mobile/features/auth/domain/user.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/harness.dart';

void main() {
  late NetworkHarness harness;

  setUp(() => harness = NetworkHarness());

  test('a session survives an app restart', () async {
    final user = await harness.signInAs(UserRole.courier);

    final restarted = SessionStore(harness.store);
    final restored = await restarted.restore();

    expect(restored!.user.id, user.id);
    expect(restored.refreshToken, harness.sessions.current!.refreshToken);
  });

  test('an unreadable stored session is removed', () async {
    harness.store.values['session'] = '{"access_token": 1}';
    expect(await harness.sessions.restore(), isNull);
    expect(harness.store.values, isEmpty);
  });

  test('registers a courier and signs them in', () async {
    final session = await harness.auth.register(
      email: ' new@example.com ',
      fullName: 'New Courier',
      password: 'long-enough-password',
      role: UserRole.courier,
    );
    expect(session.user.email, 'new@example.com');
    expect(harness.sessions.current, same(session));
  });

  test('a wrong password reports the reason and stores nothing', () async {
    await expectLater(
      harness.auth.signIn(email: 'courier@example.com', password: 'wrong'),
      throwsA(
        isA<ApiException>().having(
          (error) => error.code,
          'code',
          'INVALID_CREDENTIALS',
        ),
      ),
    );
    expect(harness.store.values, isEmpty);
  });

  test('signs out without a connection', () async {
    await harness.signInAs(UserRole.courier);
    harness.adapter.offline = true;
    await harness.auth.signOut();
    expect(harness.sessions.current, isNull);
    expect(harness.store.values, isEmpty);
  });

  test('tokens never appear when a session is printed', () async {
    await harness.signInAs(UserRole.courier);
    final session = harness.sessions.current!;
    expect('$session', isNot(contains(session.accessToken)));
    expect('$session', isNot(contains(session.refreshToken)));
  });
}
