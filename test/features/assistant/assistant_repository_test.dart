import 'package:courierflow_mobile/core/network/api_exception.dart';
import 'package:courierflow_mobile/features/assistant/data/assistant_repository.dart';
import 'package:courierflow_mobile/features/assistant/domain/assistant_event.dart';
import 'package:courierflow_mobile/features/auth/domain/user.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/harness.dart';

void main() {
  late NetworkHarness harness;
  late AssistantRepository repository;

  setUp(() async {
    harness = NetworkHarness();
    await harness.signInAs(UserRole.dispatcher);
    repository = AssistantRepository(harness.clients.authenticated);
  });

  Matcher failsWith(String code) =>
      throwsA(isA<ApiException>().having((error) => error.code, 'code', code));

  test('streams lookups, sources, text and the end, in that order', () async {
    final number = harness.backend.shipments.first.trackingNumber;
    final events = await repository
        .ask('What if delivery of $number fails?')
        .toList();

    expect(events.whereType<AssistantToolCall>().map((call) => call.tool), [
      'get_shipment_status',
      'evaluate_shipment_risk',
    ]);
    expect(
      events.whereType<AssistantCitation>().single.citation,
      'failed_delivery_sop#required-steps',
    );
    final text = events
        .whereType<AssistantToken>()
        .map((token) => token.text)
        .join();
    expect(text, startsWith('Shipment $number'));
    expect(text, contains('[source: failed_delivery_sop#required-steps]'));
    expect(events.last, isA<AssistantDone>());
  });

  test('reports a question the procedures do not cover', () async {
    final events = await repository.ask('What is the weather?').toList();
    expect((events.last as AssistantDone).abstained, isTrue);
    expect(events.whereType<AssistantCitation>(), isEmpty);
  });

  test('refreshes an expired token before the stream starts', () async {
    harness.backend.expireAccessTokens();
    final events = await repository.ask('When is an SLA breached?').toList();
    expect(events.last, isA<AssistantDone>());
    expect(harness.countRequests('/auth/refresh'), 1);
  });

  test('an answer that stops halfway is an error', () async {
    final received = <AssistantEvent>[];
    await expectLater(
      repository.ask('When is an SLA breached?').forEach((event) {
        received.add(event);
        if (event is AssistantToken) harness.adapter.offline = true;
      }),
      failsWith('STREAM_INTERRUPTED'),
    );
    expect(received.whereType<AssistantToken>(), isNotEmpty);
  });

  test('is closed to other roles', () async {
    await harness.signInAs(UserRole.courier);
    await expectLater(
      repository.ask('When is an SLA breached?').toList(),
      failsWith('FORBIDDEN'),
    );
  });
}
