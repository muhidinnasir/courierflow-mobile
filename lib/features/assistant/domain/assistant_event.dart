/// Events of `POST /api/v1/assistant/ask/stream`, in the order they arrive.
sealed class AssistantEvent {
  const AssistantEvent();
}

/// A live lookup the assistant made before answering.
class AssistantToolCall extends AssistantEvent {
  const AssistantToolCall({required this.tool, required this.result});

  factory AssistantToolCall.fromJson(Map<String, dynamic> json) =>
      AssistantToolCall(
        tool: json['tool'] as String,
        result: json['result'] as Map<String, dynamic>,
      );

  final String tool;
  final Map<String, dynamic> result;
}

/// A section of a written procedure the answer is based on.
class AssistantCitation extends AssistantEvent {
  const AssistantCitation({
    required this.citation,
    required this.title,
    required this.section,
  });

  factory AssistantCitation.fromJson(Map<String, dynamic> json) =>
      AssistantCitation(
        citation: json['citation'] as String,
        title: json['title'] as String,
        section: json['section'] as String,
      );

  final String citation;
  final String title;
  final String section;
}

class AssistantToken extends AssistantEvent {
  const AssistantToken(this.text);

  final String text;
}

class AssistantDone extends AssistantEvent {
  const AssistantDone({required this.engine, required this.abstained});

  final String engine;

  /// The assistant found nothing relevant and declined to answer.
  final bool abstained;
}
