import 'package:flutter/material.dart';

/// Direction C, "Tonal": Material 3 with conviction. Ink-coloured primary
/// actions, big soft shapes, and one colour per kind of reminder (sky for
/// time, sage for places, peach for what is due now). Fixed palette in light
/// and dark; Bricolage Grotesque for display text, Figtree for everything
/// else, Noto Sans Bengali as the fallback for Bangla.
const kDisplayFont = 'BricolageGrotesque';
const kBodyFont = 'Figtree';
const kFontFallback = <String>['NotoSansBengali'];

/// The soft shadow that lifts cards, tiles and the map off the background.
/// Light theme only: shadows do not show on near-black, so the dark theme
/// uses a faint outline instead.
const kSectionElevation = 3.0;
const kSectionShadow = Color(0x55000000);

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final tones = dark ? TonalColors.dark : TonalColors.light;

  final ink = dark ? const Color(0xFFECEEF1) : const Color(0xFF15171A);
  final muted = dark ? const Color(0xFF9AA3AE) : const Color(0xFF4D5560);
  final background = dark ? const Color(0xFF121417) : const Color(0xFFECEFF3);
  final card = dark ? const Color(0xFF1B1E23) : Colors.white;
  final high = dark ? const Color(0xFF262A30) : const Color(0xFFE4E8EE);
  final field = dark ? const Color(0xFF1F2328) : const Color(0xFFF0F3F6);
  final divider = dark ? const Color(0xFF2A2E34) : const Color(0xFFEDF0F3);

  final scheme = ColorScheme(
    brightness: brightness,
    primary: ink,
    onPrimary: background,
    primaryContainer: tones.place.container,
    onPrimaryContainer: tones.place.onContainer,
    secondary: tones.time.accent,
    onSecondary: background,
    secondaryContainer: tones.time.container,
    onSecondaryContainer: tones.time.onContainer,
    tertiary: tones.now.accent,
    onTertiary: background,
    tertiaryContainer: tones.now.container,
    onTertiaryContainer: tones.now.onContainer,
    error: dark ? const Color(0xFFFFB4AB) : const Color(0xFFBA1A1A),
    onError: dark ? const Color(0xFF690005) : Colors.white,
    surface: background,
    onSurface: ink,
    onSurfaceVariant: muted,
    surfaceContainerLowest: card,
    surfaceContainerLow: card,
    surfaceContainer: card,
    surfaceContainerHigh: high,
    surfaceContainerHighest: high,
    outline: muted,
    outlineVariant: divider,
    inverseSurface: ink,
    onInverseSurface: background,
    shadow: Colors.black,
    scrim: Colors.black,
  );

  final base = ThemeData(brightness: brightness, useMaterial3: true).textTheme;
  TextStyle? display(TextStyle? s, {double? size, double spacing = -0.02}) => s?.copyWith(
        fontFamily: kDisplayFont,
        fontFamilyFallback: kFontFallback,
        fontWeight: FontWeight.w700,
        fontSize: size,
        letterSpacing: (size ?? s.fontSize ?? 16) * spacing,
      );
  final textTheme = base
      .apply(fontFamily: kBodyFont, fontFamilyFallback: kFontFallback, bodyColor: ink, displayColor: ink)
      .copyWith(
        displayLarge: display(base.displayLarge),
        displayMedium: display(base.displayMedium),
        displaySmall: display(base.displaySmall),
        headlineLarge: display(base.headlineLarge, size: 32),
        headlineMedium: display(base.headlineMedium, size: 30),
        headlineSmall: display(base.headlineSmall, size: 24),
        titleLarge: display(base.titleLarge, size: 26),
      )
      .apply(bodyColor: ink, displayColor: ink);

  final pill = const StadiumBorder();
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: kBodyFont,
    fontFamilyFallback: kFontFallback,
    textTheme: textTheme,
    scaffoldBackgroundColor: background,
    extensions: [tones],
    appBarTheme: AppBarTheme(
      backgroundColor: background,
      foregroundColor: ink,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: textTheme.titleLarge,
    ),
    cardTheme: CardThemeData(
      elevation: dark ? 0 : kSectionElevation,
      shadowColor: kSectionShadow,
      margin: EdgeInsets.zero,
      color: card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: dark ? const BorderSide(color: Color(0xFF343A43)) : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: field,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: BorderSide(color: ink, width: 2),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: ink,
      foregroundColor: background,
      elevation: 0,
      focusElevation: 0,
      hoverElevation: 0,
      highlightElevation: 0,
      shape: pill,
      extendedTextStyle: const TextStyle(fontFamily: kBodyFont, fontSize: 16, fontWeight: FontWeight.w600),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 48),
        shape: pill,
        textStyle: const TextStyle(fontFamily: kBodyFont, fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        shape: pill,
        side: BorderSide(color: divider, width: 1.5),
        textStyle: const TextStyle(fontFamily: kBodyFont, fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: ink, shape: pill)),
    iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: ink)),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: high,
        foregroundColor: ink,
        selectedBackgroundColor: ink,
        selectedForegroundColor: background,
        side: BorderSide.none,
        shape: pill,
      ),
    ),
    chipTheme: ChipThemeData(
      shape: pill,
      side: BorderSide.none,
      backgroundColor: high,
      selectedColor: ink,
      labelStyle: TextStyle(fontFamily: kBodyFont, fontSize: 14, fontWeight: FontWeight.w500, color: ink),
      secondaryLabelStyle:
          TextStyle(fontFamily: kBodyFont, fontSize: 14, fontWeight: FontWeight.w600, color: background),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? tones.place.container : null),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? tones.place.accent : null),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: background,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: background,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    listTileTheme: const ListTileThemeData(contentPadding: EdgeInsets.symmetric(horizontal: 16)),
    dividerTheme: DividerThemeData(color: divider, space: 1),
  );
}

/// The colours one kind of reminder owns.
@immutable
class KindTone {
  const KindTone({required this.container, required this.onContainer, required this.accent});

  /// Card / tile fill.
  final Color container;

  /// Text on [container].
  final Color onContainer;

  /// Icons and key facts: on [container], or on a plain card.
  final Color accent;


  static KindTone lerp(KindTone a, KindTone b, double t) => KindTone(
        container: Color.lerp(a.container, b.container, t)!,
        onContainer: Color.lerp(a.onContainer, b.onContainer, t)!,
        accent: Color.lerp(a.accent, b.accent, t)!,
      );
}

/// Per-kind colours plus the "due now" hero colours, for light and dark.
@immutable
class TonalColors extends ThemeExtension<TonalColors> {
  const TonalColors({
    required this.time,
    required this.place,
    required this.now,
    required this.nowLabel,
    required this.nowAction,
    required this.onNowAction,
    required this.nowGhost,
  });

  final KindTone time;
  final KindTone place;
  final KindTone now;

  /// Small label on the "now" card ("Due · every day").
  final Color nowLabel;

  /// Primary button on the "now" card, and its text.
  final Color nowAction;
  final Color onNowAction;

  /// Secondary (snooze) button fill on the "now" card.
  final Color nowGhost;

  static const light = TonalColors(
    time: KindTone(container: Color(0xFFD6E2FF), onContainer: Color(0xFF0E1A3A), accent: Color(0xFF1A2D5C)),
    place: KindTone(container: Color(0xFFCDEBD9), onContainer: Color(0xFF0B2E1D), accent: Color(0xFF11402A)),
    now: KindTone(container: Color(0xFFFFDCCB), onContainer: Color(0xFF1F0A00), accent: Color(0xFF1F0A00)),
    nowLabel: Color(0xFF3B1200),
    nowAction: Color(0xFF1F0A00),
    onNowAction: Color(0xFFFFE3D6),
    nowGhost: Color(0x73FFFFFF),
  );

  static const dark = TonalColors(
    time: KindTone(container: Color(0xFF23345F), onContainer: Color(0xFFDCE6FF), accent: Color(0xFFB9CCFF)),
    place: KindTone(container: Color(0xFF1B3D2C), onContainer: Color(0xFFD3F0DF), accent: Color(0xFF9FD9B8)),
    now: KindTone(container: Color(0xFF4A2618), onContainer: Color(0xFFFFD5C2), accent: Color(0xFFFFB596)),
    nowLabel: Color(0xFFFFB596),
    nowAction: Color(0xFFFFB596),
    onNowAction: Color(0xFF2E1006),
    nowGhost: Color(0x1AFFFFFF),
  );

  static TonalColors of(BuildContext context) => Theme.of(context).extension<TonalColors>()!;

  @override
  TonalColors copyWith({
    KindTone? time,
    KindTone? place,
    KindTone? now,
    Color? nowLabel,
    Color? nowAction,
    Color? onNowAction,
    Color? nowGhost,
  }) =>
      TonalColors(
        time: time ?? this.time,
        place: place ?? this.place,
        now: now ?? this.now,
        nowLabel: nowLabel ?? this.nowLabel,
        nowAction: nowAction ?? this.nowAction,
        onNowAction: onNowAction ?? this.onNowAction,
        nowGhost: nowGhost ?? this.nowGhost,
      );

  @override
  TonalColors lerp(TonalColors? other, double t) {
    if (other == null) return this;
    return TonalColors(
      time: KindTone.lerp(time, other.time, t),
      place: KindTone.lerp(place, other.place, t),
      now: KindTone.lerp(now, other.now, t),
      nowLabel: Color.lerp(nowLabel, other.nowLabel, t)!,
      nowAction: Color.lerp(nowAction, other.nowAction, t)!,
      onNowAction: Color.lerp(onNowAction, other.onNowAction, t)!,
      nowGhost: Color.lerp(nowGhost, other.nowGhost, t)!,
    );
  }
}

/// Semantic colours not in ColorScheme.
extension AppColors on ColorScheme {
  Color get danger => error;
  Color get onDanger => onError;
  Color get success => brightness == Brightness.light ? const Color(0xFF2E7D32) : const Color(0xFF81C784);
}
