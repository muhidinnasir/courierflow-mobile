import 'package:material_ui/material_ui.dart';

import 'theme.dart';

enum NoticeTone { plain, warning, error }

/// A message in the flow of a screen, with the way forward next to it.
class Notice extends StatelessWidget {
  const Notice({
    required this.message,
    this.icon,
    this.tone = NoticeTone.plain,
    this.actions = const [],
    super.key,
  });

  final String message;
  final IconData? icon;
  final NoticeTone tone;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = Palette.of(context);
    final (foreground, background) = switch (tone) {
      NoticeTone.plain => (theme.colorScheme.onSurface, palette.raised),
      NoticeTone.warning => (palette.warning, palette.warningSurface),
      NoticeTone.error => (theme.colorScheme.primary, palette.raised),
    };
    return Semantics(
      liveRegion: true,
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: background,
          border: BorderDirectional(
            start: BorderSide(color: foreground, width: 3),
          ),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (icon case final icon?) ...[
                    Icon(icon, size: 20, color: foreground),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Text(
                      message,
                      style: theme.textTheme.bodyMedium!.copyWith(
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
              if (actions.isNotEmpty)
                Padding(
                  // Lines the button labels up with the message.
                  padding: EdgeInsetsDirectional.only(
                    start: icon == null ? 0 : 18,
                  ),
                  child: Wrap(spacing: 4, children: actions),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The dashed edge along which one waybill tears off from the next.
class TearLine extends StatelessWidget {
  const TearLine({super.key});

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size(double.infinity, 1),
    painter: _DashPainter(Palette.of(context).line),
  );
}

class _DashPainter extends CustomPainter {
  const _DashPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5;
    for (var x = 0.0; x < size.width; x += 9) {
      canvas.drawLine(Offset(x, 0), Offset(x + 5, 0), paint);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}
