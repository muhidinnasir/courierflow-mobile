import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/network/api_exception.dart';
import '../domain/assistant_event.dart';

enum AnswerPhase { idle, streaming, done, stopped, failed }

class AssistantState {
  const AssistantState({
    this.phase = AnswerPhase.idle,
    this.question = '',
    this.answer = '',
    this.lookups = const [],
    this.sources = const [],
    this.abstained = false,
    this.error,
  });

  final AnswerPhase phase;
  final String question;
  final String answer;
  final List<AssistantToolCall> lookups;
  final List<AssistantCitation> sources;
  final bool abstained;
  final String? error;

  AssistantState copyWith({
    AnswerPhase? phase,
    String? answer,
    List<AssistantToolCall>? lookups,
    List<AssistantCitation>? sources,
    bool? abstained,
    String? error,
  }) => AssistantState(
    phase: phase ?? this.phase,
    question: question,
    answer: answer ?? this.answer,
    lookups: lookups ?? this.lookups,
    sources: sources ?? this.sources,
    abstained: abstained ?? this.abstained,
    error: error ?? this.error,
  );
}

final assistantProvider = NotifierProvider<AssistantController, AssistantState>(
  AssistantController.new,
);

class AssistantController extends Notifier<AssistantState> {
  StreamSubscription<AssistantEvent>? _answer;

  @override
  AssistantState build() {
    // One user's answers must not be on screen for the next.
    ref.watch(currentUserProvider);
    ref.onDispose(() => _answer?.cancel());
    return const AssistantState();
  }

  void ask(String question) {
    unawaited(_answer?.cancel());
    state = AssistantState(phase: AnswerPhase.streaming, question: question);
    _answer = ref
        .read(assistantRepositoryProvider)
        .ask(question)
        .listen(
          _receive,
          cancelOnError: true,
          onError: (Object error) => state = state.copyWith(
            phase: AnswerPhase.failed,
            error: error is ApiException
                ? error.message
                : 'The answer could not be read.',
          ),
        );
  }

  /// Keeps what has arrived and closes the connection.
  void stop() {
    unawaited(_answer?.cancel());
    state = state.copyWith(phase: AnswerPhase.stopped);
  }

  void _receive(AssistantEvent event) => state = switch (event) {
    AssistantToolCall() => state.copyWith(lookups: [...state.lookups, event]),
    AssistantCitation() => state.copyWith(sources: [...state.sources, event]),
    AssistantToken(:final text) => state.copyWith(answer: state.answer + text),
    AssistantDone(:final abstained) => state.copyWith(
      phase: AnswerPhase.done,
      abstained: abstained,
    ),
  };
}
