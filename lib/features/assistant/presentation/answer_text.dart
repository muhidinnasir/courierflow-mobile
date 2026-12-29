import 'package:material_ui/material_ui.dart';

/// Renders the little Markdown the assistant writes: `**bold**`, `` `code` ``
/// and `[source: …]`, which becomes the number of that source in the list
/// below the answer.
class AnswerText extends StatelessWidget {
  const AnswerText({
    required this.text,
    required this.sources,
    required this.isComplete,
    super.key,
  });

  static final _markup = RegExp(
    r'\*\*(.+?)\*\*|`([^`]+)`|\s*\[source: ([^\]]+)\]',
  );

  /// Markup that is still arriving, held back so it never flashes up raw.
  static final _unfinished = RegExp(r'(\s*\[[^\]]*|\*\*?[^*]*\*?|`[^`]*)$');

  final String text;
  final List<String> sources;
  final bool isComplete;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(children: _spans(context)),
    style: Theme.of(context).textTheme.bodyLarge,
  );

  List<InlineSpan> _spans(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final spans = <InlineSpan>[];
    var position = 0;
    for (final match in _markup.allMatches(text)) {
      spans.add(TextSpan(text: text.substring(position, match.start)));
      position = match.end;
      if (match[1] case final bold?) {
        spans.add(
          TextSpan(
            text: bold,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontVariations: [FontVariation.weight(600)],
            ),
          ),
        );
      } else if (match[2] case final code?) {
        spans.add(TextSpan(text: code.replaceAll('_', ' ')));
      } else {
        final number = sources.indexOf(match[3]!) + 1;
        spans.add(
          TextSpan(
            text: ' [$number]',
            semanticsLabel: ', source $number',
            style: TextStyle(color: colors.primary),
          ),
        );
      }
    }
    final rest = text.substring(position);
    spans.add(
      TextSpan(text: isComplete ? rest : rest.replaceFirst(_unfinished, '')),
    );
    return spans;
  }
}
