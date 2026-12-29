import 'package:courierflow_mobile/core/network/api_exception.dart';
import 'package:courierflow_mobile/features/auth/domain/user.dart';
import 'package:courierflow_mobile/features/tracking/data/tracking_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/harness.dart';

void main() {
  test('accepts a pasted number and rejects anything else', () {
    expect(
      TrackingRepository.normalize(' cf-261229-0a1b2c3d\n'),
      'CF-261229-0A1B2C3D',
    );
    expect(TrackingRepository.normalize('CF-261229'), isNull);
    expect(TrackingRepository.normalize('../auth/me'), isNull);
  });

  test('looks up without sending the signed-in user', () async {
    final harness = NetworkHarness();
    await harness.signInAs(UserRole.customer);
    final repository = TrackingRepository(harness.clients.public);
    final number = harness.backend.shipments.first.trackingNumber!;

    final tracking = await repository.track(number);

    expect(tracking.trackingNumber, number);
    expect(tracking.milestones, isNotEmpty);
    expect(
      harness.adapter.requests.last.headers,
      isNot(contains('Authorization')),
    );
  });

  test('an unknown number is reported as such', () async {
    final repository = TrackingRepository(NetworkHarness().clients.public);
    await expectLater(
      repository.track('CF-000000-00000000'),
      throwsA(
        isA<ApiException>().having(
          (error) => error.code,
          'code',
          'SHIPMENT_NOT_FOUND',
        ),
      ),
    );
  });
}
