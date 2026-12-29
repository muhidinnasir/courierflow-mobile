import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../ui/notice.dart';
import '../../../ui/theme.dart';
import '../domain/assistant_event.dart';
import 'answer_text.dart';
import 'assistant_controller.dart';

const _examples = [
  'What happens after two failed delivery attempts?',
  'When do I escalate a late shipment?',
  'How soon must an express shipment be assigned?',
];

/// Questions about procedures and shipments, for dispatchers.
class AssistantScreen extends ConsumerStatefulWidget {
  const AssistantScreen({super.key});

  @override
  ConsumerState<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends ConsumerState<AssistantScreen> {
  final _question = TextEditingController();

  @override
  void dispose() {
    _question.dispose();
    super.dispose();
  }

  void _ask(String question) {
    final trimmed = question.trim();
    if (trimmed.length < 3) return;
    FocusScope.of(context).unfocus();
    _question.clear();
    ref.read(assistantProvider.notifier).ask(trimmed);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(assistantProvider);
    final streaming = state.phase == AnswerPhase.streaming;
    return Scaffold(
      appBar: AppBar(title: const Text('Dispatch assistant')),
      body: Column(
        children: [
          Expanded(
            child: state.phase == AnswerPhase.idle
                ? _Examples(onAsk: _ask)
                : _Answer(state: state, onRetry: () => _ask(state.question)),
          ),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(20, 8, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('assistant.question'),
                    controller: _question,
                    decoration: const InputDecoration(
                      labelText: 'Ask about a procedure or a shipment',
                    ),
                    minLines: 1,
                    maxLines: 3,
                    maxLength: 1000,
                    buildCounter:
                        (
                          _, {
                          required currentLength,
                          required isFocused,
                          required maxLength,
                        }) => null,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.send,
                    onSubmitted: _ask,
                  ),
                ),
                const SizedBox(width: 4),
                if (streaming)
                  IconButton(
                    key: const Key('assistant.stop'),
                    tooltip: 'Stop answering',
                    onPressed: ref.read(assistantProvider.notifier).stop,
                    icon: const Icon(Icons.stop_circle_outlined),
                  )
                else
                  IconButton(
                    key: const Key('assistant.send'),
                    tooltip: 'Ask',
                    onPressed: () => _ask(_question.text),
                    icon: const Icon(Icons.send_outlined),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Examples extends StatelessWidget {
  const _Examples({required this.onAsk});

  final ValueChanged<String> onAsk;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      children: [
        Text(
          'Answers come from the written procedures and live shipment data, '
          'and name their sources. Include a tracking number to ask about one '
          'shipment.',
          style: text.bodyMedium!.copyWith(color: Palette.of(context).muted),
        ),
        const SizedBox(height: 20),
        for (final example in _examples) ...[
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(example, style: text.titleMedium),
            onTap: () => onAsk(example),
          ),
          const TearLine(),
        ],
      ],
    );
  }
}

class _Answer extends StatelessWidget {
  const _Answer({required this.state, required this.onRetry});

  final AssistantState state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = text.bodySmall!.copyWith(color: Palette.of(context).muted);
    final streaming = state.phase == AnswerPhase.streaming;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        Semantics(
          header: true,
          child: Text(state.question, style: text.headlineSmall),
        ),
        const SizedBox(height: 16),
        for (final lookup in state.lookups)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(_describe(lookup), style: muted),
          ),
        if (state.lookups.isNotEmpty) const SizedBox(height: 8),
        if (streaming && state.answer.isEmpty)
          Text('Looking through the procedures', style: muted),
        // Announced once, when complete. Word by word it would be unusable
        // with a screen reader.
        Semantics(
          liveRegion: !streaming,
          child: AnswerText(
            key: const Key('assistant.answer'),
            text: state.answer,
            sources: [for (final source in state.sources) source.citation],
            isComplete: !streaming,
          ),
        ),
        const SizedBox(height: 16),
        if (state.phase == AnswerPhase.stopped)
          Text('Stopped. This answer is not complete.', style: muted),
        if (state.abstained)
          const Notice(
            message:
                'The assistant only answers from the procedures and shipment '
                'records. Try naming the situation, or add a tracking number.',
            icon: Icons.info_outline,
          ),
        if (state.phase == AnswerPhase.failed)
          Notice(
            message: state.error!,
            icon: Icons.error_outline,
            tone: NoticeTone.error,
            actions: [
              TextButton(onPressed: onRetry, child: const Text('Ask again')),
            ],
          ),
        if (state.sources.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text('Sources', style: text.titleSmall),
          const SizedBox(height: 4),
          for (final (index, source) in state.sources.indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                '[${index + 1}] ${source.title}, ${source.section}',
                style: text.bodySmall,
              ),
            ),
        ],
      ],
    );
  }

  String _describe(AssistantToolCall call) {
    final result = call.result;
    return switch (call.tool) {
      'get_shipment_status' =>
        'Looked up ${result['tracking_number']}, '
            '${result['origin_city']} to ${result['destination_city']}',
      'evaluate_shipment_risk' =>
        'Checked its deadline: ${result['risk_level']} risk',
      _ => 'Used ${call.tool.replaceAll('_', ' ')}',
    };
  }
}
