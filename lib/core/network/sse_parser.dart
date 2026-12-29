import 'dart:async';
import 'dart:convert';

class SseMessage {
  const SseMessage({required this.event, required this.data});

  final String event;
  final String data;
}

/// Decodes a `text/event-stream` body.
///
/// Network chunks do not line up with events, or even with characters, so
/// bytes are decoded and split into lines before any event is assembled. An
/// event the connection cut short is dropped, as the specification requires.
Stream<SseMessage> parseServerSentEvents(Stream<List<int>> bytes) async* {
  final lines = bytes
      .cast<List<int>>()
      .transform(utf8.decoder)
      .transform(const LineSplitter());
  var event = 'message';
  final data = <String>[];

  await for (final line in lines) {
    if (line.isEmpty) {
      if (data.isNotEmpty) {
        yield SseMessage(event: event, data: data.join('\n'));
      }
      event = 'message';
      data.clear();
      continue;
    }
    if (line.startsWith(':')) continue;

    final colon = line.indexOf(':');
    final field = colon == -1 ? line : line.substring(0, colon);
    var value = colon == -1 ? '' : line.substring(colon + 1);
    if (value.startsWith(' ')) value = value.substring(1);

    switch (field) {
      case 'event':
        event = value;
      case 'data':
        data.add(value);
    }
  }
}
