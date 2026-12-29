import 'dart:convert';

import 'package:courierflow_mobile/core/network/sse_parser.dart';
import 'package:flutter_test/flutter_test.dart';

Future<List<(String, String)>> parse(List<List<int>> chunks) async => [
  await for (final message in parseServerSentEvents(
    Stream.fromIterable(chunks),
  ))
    (message.event, message.data),
];

void main() {
  const body =
      'event: token\ndata: {"text": "ሀዋሳ"}\n\n'
      'event: done\ndata: {"abstained": false}\n\n';
  const expected = [
    ('token', '{"text": "ሀዋሳ"}'),
    ('done', '{"abstained": false}'),
  ];

  test(
    'reads events whatever the chunk size, even inside a character',
    () async {
      final bytes = utf8.encode(body);
      for (var size = 1; size <= bytes.length; size++) {
        final chunks = [
          for (var start = 0; start < bytes.length; start += size)
            bytes.sublist(start, (start + size).clamp(0, bytes.length)),
        ];
        expect(await parse(chunks), expected, reason: 'chunk size $size');
      }
    },
  );

  test('accepts CRLF, comments and multi-line data', () async {
    final messages = await parse([
      utf8.encode(
        ': keep-alive\r\n\r\nevent: note\r\ndata: a\r\ndata: b\r\n\r\n',
      ),
    ]);
    expect(messages, [('note', 'a\nb')]);
  });

  test('drops an event the connection cut short', () async {
    final messages = await parse([
      utf8.encode('data: whole\n\nevent: token\ndata: {"te'),
    ]);
    expect(messages, [('message', 'whole')]);
  });
}
