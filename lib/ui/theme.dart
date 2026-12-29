import 'package:material_ui/material_ui.dart';

/// The CourierFlow palette, shared with the web console.
@immutable
class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.muted,
    required this.line,
    required this.raised,
    required this.success,
    required this.warning,
    required this.warningSurface,
  });

  static const light = Palette(
    muted: Color(0xFF55544C),
    line: Color(0xFFCBC8BD),
    raised: Color(0xFFFFFFFF),
    success: Color(0xFF1E6B45),
    warning: Color(0xFF8A4B00),
    warningSurface: Color(0xFFF7E6C8),
  );

  static const dark = Palette(
    muted: Color(0xFFA8A69E),
    line: Color(0xFF3A3D45),
    raised: Color(0xFF15171C),
    success: Color(0xFF6CCB98),
    warning: Color(0xFFF2B45C),
    warningSurface: Color(0xFF2E2413),
  );

  static Palette of(BuildContext context) =>
      Theme.of(context).extension<Palette>()!;

  /// Secondary text.
  final Color muted;
  final Color line;

  /// Surfaces above the page, such as fields and sheets.
  final Color raised;
  final Color success;
  final Color warning;
  final Color warningSurface;

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(Palette? other, double t) =>
      other == null || t < 0.5 ? this : other;
}

const displayFont = 'Bricolage Grotesque';

ThemeData buildTheme(Brightness brightness) {
  final isLight = brightness == Brightness.light;
  final palette = isLight ? Palette.light : Palette.dark;
  final ink = isLight ? const Color(0xFF15150F) : const Color(0xFFF1EFE9);
  final page = isLight ? const Color(0xFFF6F4EE) : const Color(0xFF0A0B0D);
  final accent = isLight ? const Color(0xFFC43C17) : const Color(0xFFFF6A3D);
  final onAccent = isLight ? Colors.white : const Color(0xFF170A04);

  final colors = ColorScheme.fromSeed(seedColor: accent, brightness: brightness)
      .copyWith(
        primary: accent,
        onPrimary: onAccent,
        secondary: ink,
        onSecondary: page,
        secondaryContainer: ink,
        onSecondaryContainer: page,
        surface: page,
        onSurface: ink,
        onSurfaceVariant: palette.muted,
        surfaceContainer: page,
        surfaceContainerLow: palette.raised,
        surfaceContainerHigh: palette.raised,
        surfaceContainerHighest: palette.raised,
        outline: palette.muted,
        outlineVariant: palette.line,
        inverseSurface: ink,
        onInverseSurface: page,
        surfaceTint: Colors.transparent,
      );

  TextStyle display(double size, double height, [int weight = 650]) =>
      TextStyle(
        fontFamily: displayFont,
        fontSize: size,
        height: height,
        letterSpacing: size * -0.02,
        fontWeight: FontWeight.w600,
        fontVariations: [
          FontVariation.weight(weight.toDouble()),
          FontVariation.opticalSize(size.clamp(12, 96)),
        ],
        color: ink,
      );
  TextStyle body(double size, double height, [int weight = 400]) => TextStyle(
    fontFamily: 'Geist',
    fontSize: size,
    height: height,
    fontWeight: FontWeight(weight),
    fontVariations: [FontVariation.weight(weight.toDouble())],
    color: ink,
  );

  final text = TextTheme(
    displaySmall: display(34, 1.08),
    headlineMedium: display(28, 1.12),
    headlineSmall: display(23, 1.16),
    titleLarge: display(20, 1.2),
    titleMedium: body(16, 1.4, 600),
    titleSmall: body(14, 1.4, 600),
    bodyLarge: body(16, 1.5),
    bodyMedium: body(15, 1.5),
    bodySmall: body(13, 1.45),
    labelLarge: body(15, 1.3, 600),
    labelMedium: body(13, 1.3, 500),
    labelSmall: body(12, 1.3, 500),
  );

  const buttonShape = StadiumBorder();
  const buttonSize = Size(64, 52);
  final fieldBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: BorderSide(color: palette.muted),
  );

  return ThemeData(
    colorScheme: colors,
    scaffoldBackgroundColor: page,
    fontFamily: 'Geist',
    textTheme: text,
    extensions: [palette],
    appBarTheme: AppBarTheme(
      backgroundColor: page,
      foregroundColor: ink,
      centerTitle: false,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: text.titleLarge,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: page,
      elevation: 0,
      height: 68,
      indicatorColor: ink,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected) ? page : palette.muted,
        ),
      ),
      labelTextStyle: WidgetStatePropertyAll(text.labelSmall),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: buttonSize,
        shape: buttonShape,
        textStyle: text.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: buttonSize,
        shape: buttonShape,
        foregroundColor: ink,
        side: BorderSide(color: palette.muted),
        textStyle: text.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        textStyle: text.labelLarge,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: palette.raised,
      border: fieldBorder,
      enabledBorder: fieldBorder,
      focusedBorder: fieldBorder.copyWith(
        borderSide: BorderSide(color: accent, width: 2),
      ),
      labelStyle: text.bodyMedium!.copyWith(color: palette.muted),
      helperStyle: text.bodySmall!.copyWith(color: palette.muted),
      errorMaxLines: 3,
      helperMaxLines: 3,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: page,
      selectedColor: ink,
      side: BorderSide(color: palette.muted),
      shape: buttonShape,
      showCheckmark: false,
      labelStyle: text.labelMedium,
      secondaryLabelStyle: text.labelMedium!.copyWith(color: page),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: palette.raised,
      showDragHandle: true,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: ink,
      contentTextStyle: text.bodyMedium!.copyWith(color: page),
      actionTextColor: isLight
          ? const Color(0xFFFF8F6B)
          : const Color(0xFFA62F0F),
    ),
    dividerTheme: DividerThemeData(color: palette.line, space: 1),
  );
}
