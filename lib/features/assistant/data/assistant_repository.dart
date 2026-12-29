import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/network/sse_parser.dart';
import '../domain/assistant_event.dart';

class AssistantRepository {
  const AssistantRepository(this._dio);

  static const _cutOff = ApiException(
    code: 'STREAM_INTERRUPTED',
    message: 'The connection dropped before the answer was complete.',
  );

  final Dio _dio;

  /// Streams the answer to [question]. Throws an [ApiException] when it cannot
  /// start, or when it stops before the closing event. Cancelling the
  /// subscription closes the connection.
  Stream<AssistantEvent> ask(String question) async* {
    final cancelToken = CancelToken();
    try {
      final response = await mapApiErrors(
        () => _dio.post<ResponseBody>(
          '/assistant/ask/stream',
          data: {'question': question},
          cancelToken: cancelToken,
          options: Options(
            responseType: ResponseType.stream,
            headers: {'Accept': 'text/event-stream'},
          ),
        ),
      );
      final messages = parseServerSentEvents(response.data!.stream);
      await for (final message in _guard(messages)) {
        final event = _decode(message);
        if (event == null) continue;
        yield event;
        if (event is AssistantDone) return;
      }
      throw _cutOff;
    } finally {
      cancelToken.cancel();
    }
  }

  /// A connection can fail halfway with an error from any network layer.
  Stream<SseMessage> _guard(Stream<SseMessage> messages) =>
      messages.handleError((Object _) => throw _cutOff);

  AssistantEvent? _decode(SseMessage message) {
    final json = jsonDecode(message.data) as Map<String, dynamic>;
    return switch (message.event) {
      'tool_call' => AssistantToolCall.fromJson(json),
      'citation' => AssistantCitation.fromJson(json),
      'token' => AssistantToken(json['text'] as String),
      'done' => AssistantDone(
        engine: json['engine'] as String,
        abstained: json['abstained'] as bool,
      ),
      // Later API versions may add events this app does not know.
      _ => null,
    };
  }
}
