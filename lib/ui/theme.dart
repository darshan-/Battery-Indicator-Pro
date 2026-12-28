import 'package:material_ui/material_ui.dart';

/// Colour tokens for the two themes. Every surface in the app pulls from here
/// so the whole product keeps one consistent, instrument-like palette.
@immutable
class BbPalette extends ThemeExtension<BbPalette> {
  const BbPalette({
    required this.isDark,
    required this.bg,
    required this.surface,
    required this.surfaceAlt,
    required this.surfaceHigh,
    required this.border,
    required this.text,
    required this.muted,
    required this.faint,
    required this.accent,
    required this.accentInk,
    required this.onAccent,
    required this.mint,
    required this.amber,
    required this.coral,
    required this.sky,
    required this.good,
    required this.warn,
    required this.low,
    required this.navBg,
  });

  final bool isDark;
  final Color bg;
  final Color surface;
  final Color surfaceAlt;
  final Color surfaceHigh;
  final Color border;
  final Color text;
  final Color muted;
  final Color faint;
  final Color accent;
  final Color accentInk;
  final Color onAccent;
  final Color mint;
  final Color amber;
  final Color coral;
  final Color sky;
  final Color good;
  final Color warn;
  final Color low;
  final Color navBg;

  static const BbPalette dark = BbPalette(
    isDark: true,
    bg: Color(0xFF070B09),
    surface: Color(0xFF0F1512),
    surfaceAlt: Color(0xFF151D19),
    surfaceHigh: Color(0xFF1C2722),
    border: Color(0xFF1F2B25),
    text: Color(0xFFF3F7F0),
    muted: Color(0xFF93A298),
    faint: Color(0xFF5E6E64),
    accent: Color(0xFFC9F34A),
    accentInk: Color(0xFFC9F34A),
    onAccent: Color(0xFF0B1109),
    mint: Color(0xFF57E3AE),
    amber: Color(0xFFF5C24B),
    coral: Color(0xFFFF6B5E),
    sky: Color(0xFF6FD4FF),
    good: Color(0xFFC9F34A),
    warn: Color(0xFFF5C24B),
    low: Color(0xFFFF6B5E),
    navBg: Color(0xFF0C120F),
  );

  static const BbPalette light = BbPalette(
    isDark: false,
    bg: Color(0xFFF2F4EC),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFE8EEE0),
    surfaceHigh: Color(0xFFDDE6D3),
    border: Color(0xFFDCE3D1),
    text: Color(0xFF0F1611),
    muted: Color(0xFF5C6B60),
    faint: Color(0xFF8A998E),
    accent: Color(0xFFC9F34A),
    accentInk: Color(0xFF3F6B00),
    onAccent: Color(0xFF0B1109),
    mint: Color(0xFF0C8560),
    amber: Color(0xFFB47A00),
    coral: Color(0xFFD0453A),
    sky: Color(0xFF0B6F9C),
    good: Color(0xFF3F7A00),
    warn: Color(0xFFB87A00),
    low: Color(0xFFD0453A),
    navBg: Color(0xFFFFFFFF),
  );

  Color levelColor(int percent) {
    if (percent >= 50) return good;
    if (percent >= 20) return warn;
    return low;
  }

  Color forStatusCategory(String category) {
    switch (category) {
      case 'charging':
        return mint;
      case 'full':
        return good;
      case 'unplugged':
        return sky;
      case 'plugged':
        return accentInk;
      default:
        return muted;
    }
  }

  @override
  BbPalette copyWith({
    bool? isDark,
    Color? bg,
    Color? surface,
    Color? surfaceAlt,
    Color? surfaceHigh,
    Color? border,
    Color? text,
    Color? muted,
    Color? faint,
    Color? accent,
    Color? accentInk,
    Color? onAccent,
    Color? mint,
    Color? amber,
    Color? coral,
    Color? sky,
    Color? good,
    Color? warn,
    Color? low,
    Color? navBg,
  }) {
    return BbPalette(
      isDark: isDark ?? this.isDark,
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      surfaceHigh: surfaceHigh ?? this.surfaceHigh,
      border: border ?? this.border,
      text: text ?? this.text,
      muted: muted ?? this.muted,
      faint: faint ?? this.faint,
      accent: accent ?? this.accent,
      accentInk: accentInk ?? this.accentInk,
      onAccent: onAccent ?? this.onAccent,
      mint: mint ?? this.mint,
      amber: amber ?? this.amber,
      coral: coral ?? this.coral,
      sky: sky ?? this.sky,
      good: good ?? this.good,
      warn: warn ?? this.warn,
      low: low ?? this.low,
      navBg: navBg ?? this.navBg,
    );
  }

  @override
  BbPalette lerp(covariant BbPalette? other, double t) {
    if (other == null) return this;
    return BbPalette(
      isDark: t < 0.5 ? isDark : other.isDark,
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceAlt: Color.lerp(surfaceAlt, other.surfaceAlt, t)!,
      surfaceHigh: Color.lerp(surfaceHigh, other.surfaceHigh, t)!,
      border: Color.lerp(border, other.border, t)!,
      text: Color.lerp(text, other.text, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      faint: Color.lerp(faint, other.faint, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentInk: Color.lerp(accentInk, other.accentInk, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      mint: Color.lerp(mint, other.mint, t)!,
      amber: Color.lerp(amber, other.amber, t)!,
      coral: Color.lerp(coral, other.coral, t)!,
      sky: Color.lerp(sky, other.sky, t)!,
      good: Color.lerp(good, other.good, t)!,
      warn: Color.lerp(warn, other.warn, t)!,
      low: Color.lerp(low, other.low, t)!,
      navBg: Color.lerp(navBg, other.navBg, t)!,
    );
  }
}

extension BbContext on BuildContext {
  BbPalette get palette => Theme.of(this).extension<BbPalette>() ?? BbPalette.dark;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
}

/// Typography helpers: Sora for display and numbers, Manrope for body copy.
TextStyle sora(
  double size, {
  FontWeight weight = FontWeight.w600,
  Color? color,
  double height = 1.1,
  double letterSpacing = -0.2,
}) {
  return TextStyle(
    fontFamily: 'Sora',
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height,
    letterSpacing: letterSpacing,
  );
}

TextStyle manrope(
  double size, {
  FontWeight weight = FontWeight.w500,
  Color? color,
  double height = 1.35,
  double letterSpacing = 0,
}) {
  return TextStyle(
    fontFamily: 'Manrope',
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height,
    letterSpacing: letterSpacing,
  );
}

ThemeData buildBbTheme(Brightness brightness) {
  final p = brightness == Brightness.dark ? BbPalette.dark : BbPalette.light;
  final isDark = brightness == Brightness.dark;

  final scheme = ColorScheme(
    brightness: brightness,
    primary: p.accent,
    onPrimary: p.onAccent,
    secondary: p.mint,
    onSecondary: p.onAccent,
    tertiary: p.sky,
    onTertiary: p.onAccent,
    error: p.coral,
    onError: Colors.white,
    surface: p.surface,
    onSurface: p.text,
    surfaceContainerHighest: p.surfaceAlt,
    onSurfaceVariant: p.muted,
    outline: p.border,
    outlineVariant: p.border,
    shadow: Colors.black54,
    scrim: Colors.black54,
    inverseSurface: p.text,
    onInverseSurface: p.bg,
  );

  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: p.bg,
    fontFamily: 'Manrope',
    visualDensity: VisualDensity.standard,
  );

  final textTheme = base.textTheme.copyWith(
    displayLarge: sora(48, weight: FontWeight.w700, color: p.text),
    displayMedium: sora(38, weight: FontWeight.w700, color: p.text),
    headlineLarge: sora(30, weight: FontWeight.w700, color: p.text),
    headlineMedium: sora(24, weight: FontWeight.w700, color: p.text),
    titleLarge: sora(18, weight: FontWeight.w600, color: p.text),
    titleMedium: sora(15, weight: FontWeight.w600, color: p.text),
    bodyLarge: manrope(15, color: p.text),
    bodyMedium: manrope(13.5, color: p.text),
    bodySmall: manrope(12, color: p.muted),
    labelLarge: manrope(14, weight: FontWeight.w700, color: p.text),
    labelMedium: manrope(12, weight: FontWeight.w600, color: p.muted),
    labelSmall: manrope(11, weight: FontWeight.w700, color: p.muted, letterSpacing: 1.1),
  );

  return base.copyWith(
    textTheme: textTheme,
    extensions: [p],
    dividerTheme: DividerThemeData(color: p.border, thickness: 1, space: 1),
    iconTheme: IconThemeData(color: p.text, size: 22),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.accent,
        foregroundColor: p.onAccent,
        minimumSize: const Size(64, 54),
        padding: const EdgeInsets.symmetric(horizontal: 22),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        textStyle: sora(15.5, weight: FontWeight.w700, letterSpacing: -0.1),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.text,
        side: BorderSide(color: p.border),
        minimumSize: const Size(64, 54),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        textStyle: sora(15, weight: FontWeight.w600, letterSpacing: -0.1),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.accentInk,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: manrope(14, weight: FontWeight.w700),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? p.onAccent : p.muted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? p.accent : p.surfaceHigh,
      ),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: p.accent,
      inactiveTrackColor: p.surfaceHigh,
      thumbColor: p.accent,
      overlayColor: p.accent.withValues(alpha: 0.14),
      trackHeight: 6,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surfaceAlt,
      hintStyle: manrope(14, color: p.faint),
      contentPadding: const EdgeInsets.all(16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: p.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: p.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: p.accentInk, width: 1.5),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: BorderSide(color: p.border),
      ),
      titleTextStyle: sora(20, weight: FontWeight.w700, color: p.text),
      contentTextStyle: manrope(14.5, color: p.muted, height: 1.45),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      modalBackgroundColor: p.surface,
      modalBarrierColor: Colors.black.withValues(alpha: 0.6),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      showDragHandle: true,
      dragHandleColor: p.surfaceHigh,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: isDark ? const Color(0xFF233129) : const Color(0xFF162019),
      contentTextStyle: const TextStyle(
        fontFamily: 'Manrope',
        fontWeight: FontWeight.w600,
        fontSize: 13.5,
        color: Color(0xFFF3F7F0),
      ),
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      actionTextColor: p.accent,
      insetPadding: const EdgeInsets.fromLTRB(16, 8, 16, 92),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.surfaceAlt,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: p.border),
      ),
      textStyle: manrope(14, weight: FontWeight.w600, color: p.text),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: p.accentInk,
      linearTrackColor: p.surfaceHigh,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: p.surfaceHigh, borderRadius: BorderRadius.circular(10)),
      textStyle: manrope(12, weight: FontWeight.w600, color: p.text),
    ),
  );
}
