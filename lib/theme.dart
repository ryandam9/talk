import 'package:flutter/material.dart';

import 'fonts.dart';

/// How the app resolves light vs. dark surfaces.
enum AppearanceMode { system, light, dark }

extension AppearanceModeLabel on AppearanceMode {
  String get label => switch (this) {
    AppearanceMode.system => 'System',
    AppearanceMode.light => 'Light',
    AppearanceMode.dark => 'Dark',
  };

  static AppearanceMode fromName(String? name) => AppearanceMode.values
      .firstWhere((m) => m.name == name, orElse: () => AppearanceMode.dark);
}

/// An immutable, fully-resolved set of colours the dashboard paints with.
///
/// Every widget reads its colours through [AppColors], which simply forwards to
/// the [AppColors.active] palette. Swapping that palette (when the user changes
/// theme or light/dark mode) and rebuilding the tree re-skins the whole app
/// without touching individual widgets.
@immutable
class AppPalette {
  const AppPalette({
    required this.brightness,
    required this.bg,
    required this.sidebar,
    required this.topbar,
    required this.surface,
    required this.surfaceAlt,
    required this.surfaceHover,
    required this.border,
    required this.borderSubtle,
    required this.cyan,
    required this.cyanBright,
    required this.violet,
    required this.green,
    required this.red,
    required this.amber,
    required this.text,
    required this.textDim,
    required this.textFaint,
    required this.accentGradient,
    required this.violetGradient,
  });

  final Brightness brightness;

  // Backgrounds.
  final Color bg;
  final Color sidebar;
  final Color topbar;
  final Color surface;
  final Color surfaceAlt;
  final Color surfaceHover;

  // Lines.
  final Color border;
  final Color borderSubtle;

  // Accents. `cyan` is the primary accent (buttons / highlights), `violet` the
  // secondary accent. The names are historical — each selectable theme swaps
  // in its own hues here.
  final Color cyan;
  final Color cyanBright;
  final Color violet;
  final Color green;
  final Color red;
  final Color amber;

  // Text.
  final Color text;
  final Color textDim;
  final Color textFaint;

  final LinearGradient accentGradient;
  final LinearGradient violetGradient;
}

/// The original "Talk" dark palette, kept byte-for-byte identical to the
/// historical hand-tuned values so the default experience is unchanged.
const AppPalette _talkDark = AppPalette(
  brightness: Brightness.dark,
  bg: Color(0xFF080A0F),
  sidebar: Color(0xFF0B0E14),
  topbar: Color(0xFF0B0E14),
  surface: Color(0xFF11151D),
  surfaceAlt: Color(0xFF161B25),
  surfaceHover: Color(0xFF1A2029),
  border: Color(0xFF1E2530),
  borderSubtle: Color(0xFF161C26),
  cyan: Color(0xFF2DD6E0),
  cyanBright: Color(0xFF34E3E8),
  violet: Color(0xFFB694F6),
  green: Color(0xFF34D399),
  red: Color(0xFFFB6F84),
  amber: Color(0xFFFBBF24),
  text: Color(0xFFE7EBF2),
  textDim: Color(0xFF98A2B3),
  textFaint: Color(0xFF64707F),
  accentGradient: LinearGradient(
    colors: [Color(0xFF2DE0DA), Color(0xFF38C7E8)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  ),
  violetGradient: LinearGradient(
    colors: [Color(0xFFB694F6), Color(0xFF7C6CF0)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  ),
);

Color _withLightness(Color c, double l) =>
    HSLColor.fromColor(c).withLightness(l.clamp(0.0, 1.0)).toColor();

/// Raises a colour's lightness to at least [min] (used to keep dark seed
/// colours legible as accents on the near-black dashboard).
Color _atLeast(Color c, double min) {
  final h = HSLColor.fromColor(c);
  return h.lightness >= min ? c : h.withLightness(min).toColor();
}

/// Caps a colour's lightness at [max] (used to keep light seed colours
/// readable as accents on white surfaces).
Color _atMost(Color c, double max) {
  final h = HSLColor.fromColor(c);
  return h.lightness <= max ? c : h.withLightness(max).toColor();
}

/// Builds a full [AppPalette] from a theme's two accent colours, reusing the
/// signature dark chrome (or a neutral light chrome) so every theme stays
/// consistent with the Talk dashboard's structure.
AppPalette _palette(Brightness brightness, Color accentSrc, Color accent2Src) {
  final dark = brightness == Brightness.dark;
  final accent = dark ? _atLeast(accentSrc, 0.56) : _atMost(accentSrc, 0.46);
  final accent2 = dark ? _atLeast(accent2Src, 0.62) : _atMost(accent2Src, 0.5);
  final accentBright = _withLightness(
    accent,
    (HSLColor.fromColor(accent).lightness + (dark ? 0.07 : -0.04)).clamp(
      0.0,
      1.0,
    ),
  );

  final accentGradient = LinearGradient(
    colors: [accent, accent2],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  final violetGradient = LinearGradient(
    colors: [accent2, accent],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  if (dark) {
    return AppPalette(
      brightness: brightness,
      bg: const Color(0xFF080A0F),
      sidebar: const Color(0xFF0B0E14),
      topbar: const Color(0xFF0B0E14),
      surface: const Color(0xFF11151D),
      surfaceAlt: const Color(0xFF161B25),
      surfaceHover: const Color(0xFF1A2029),
      border: const Color(0xFF1E2530),
      borderSubtle: const Color(0xFF161C26),
      cyan: accent,
      cyanBright: accentBright,
      violet: accent2,
      green: const Color(0xFF34D399),
      red: const Color(0xFFFB6F84),
      amber: const Color(0xFFFBBF24),
      text: const Color(0xFFE7EBF2),
      textDim: const Color(0xFF98A2B3),
      textFaint: const Color(0xFF64707F),
      accentGradient: accentGradient,
      violetGradient: violetGradient,
    );
  }
  return AppPalette(
    brightness: brightness,
    bg: const Color(0xFFF2F4F8),
    sidebar: const Color(0xFFFFFFFF),
    topbar: const Color(0xFFFFFFFF),
    surface: const Color(0xFFFFFFFF),
    surfaceAlt: const Color(0xFFF0F3F8),
    surfaceHover: const Color(0xFFE8EDF4),
    border: const Color(0xFFDDE2EB),
    borderSubtle: const Color(0xFFE9EDF4),
    cyan: accent,
    cyanBright: accentBright,
    violet: accent2,
    green: const Color(0xFF0E9E6B),
    red: const Color(0xFFD64560),
    amber: const Color(0xFFB87A00),
    text: const Color(0xFF161C26),
    textDim: const Color(0xFF5A6575),
    textFaint: const Color(0xFF8B95A6),
    accentGradient: accentGradient,
    violetGradient: violetGradient,
  );
}

/// A user-selectable theme: a name plus the two accent colours that drive its
/// palette. The default "Talk" theme keeps the original dark experience; the
/// remainder are the Australian-bird palettes from the attendance-register app.
@immutable
class AppTheme {
  const AppTheme({
    required this.id,
    required this.name,
    required this.description,
    required this.accent,
    required this.accent2,
    required this.swatches,
  });

  final String id;
  final String name;
  final String description;
  final Color accent;
  final Color accent2;

  /// Key colours shown as preview dots in the theme picker.
  final List<Color> swatches;

  AppPalette palette(Brightness brightness) =>
      _palette(brightness, accent, accent2);
}

/// Registry of every selectable theme and the logic that resolves one to a
/// concrete [AppPalette] for the active brightness.
class AppThemes {
  AppThemes._();

  static const String defaultId = 'talk';

  static const List<AppTheme> all = [
    // The original dark dashboard, unchanged. Listed first so it is the default.
    AppTheme(
      id: 'talk',
      name: 'Talk',
      description: 'The original cyan dark dashboard',
      accent: Color(0xFF2DD6E0),
      accent2: Color(0xFFB694F6),
      swatches: [Color(0xFF2DD6E0), Color(0xFFB694F6), Color(0xFF34D399)],
    ),
    // Australian bird palettes (from ryandam9/attendance-register). Each maps
    // its bright "secondary" colour to the primary accent and its "tertiary"
    // colour to the secondary accent; the swatches show all three key hues.
    AppTheme(
      id: 'bee_eater',
      name: 'Rainbow Bee-eater',
      description: 'Bright, focused, professional',
      accent: Color(0xFF007CBF),
      accent2: Color(0xFF06ABDF),
      swatches: [Color(0xFF00346E), Color(0xFF007CBF), Color(0xFF06ABDF)],
    ),
    AppTheme(
      id: 'spotted_pardalote',
      name: 'Spotted Pardalote',
      description: 'Bold, alert, high contrast',
      accent: Color(0xFFFECA00),
      accent2: Color(0xFFD36328),
      swatches: [Color(0xFFCB0300), Color(0xFFFECA00), Color(0xFFD36328)],
    ),
    AppTheme(
      id: 'plains_wanderer',
      name: 'Plains-wanderer',
      description: 'Calm, warm, earthy',
      accent: Color(0xFFE7AA01),
      accent2: Color(0xFFD09A5E),
      swatches: [Color(0xFFEDD8C5), Color(0xFFE7AA01), Color(0xFFD09A5E)],
    ),
    AppTheme(
      id: 'rose_crowned_fruit_dove',
      name: 'Rose-crowned Fruit Dove',
      description: 'Friendly, soft, colourful',
      accent: Color(0xFFEB8252),
      accent2: Color(0xFF8FA33F),
      swatches: [Color(0xFFBD338F), Color(0xFFEB8252), Color(0xFF8FA33F)],
    ),
    AppTheme(
      id: 'eastern_rosella',
      name: 'Eastern Rosella',
      description: 'Natural, bright, balanced',
      accent: Color(0xFFF4C623),
      accent2: Color(0xFF2F7AB9),
      swatches: [Color(0xFF2F533C), Color(0xFFF4C623), Color(0xFF2F7AB9)],
    ),
    AppTheme(
      id: 'oriole',
      name: 'Olivaceous Oriole',
      description: 'Mellow, golden, understated',
      accent: Color(0xFFA29EB8),
      accent2: Color(0xFFBB5645),
      swatches: [Color(0xFFB8A53F), Color(0xFFA29EB8), Color(0xFFBB5645)],
    ),
    AppTheme(
      id: 'princess_parrot',
      name: 'Princess Parrot',
      description: 'Fresh, lively, optimistic',
      accent: Color(0xFF6EB245),
      accent2: Color(0xFFCF2236),
      swatches: [Color(0xFF7090C9), Color(0xFF6EB245), Color(0xFFCF2236)],
    ),
    AppTheme(
      id: 'superb_fairy_wren',
      name: 'Superb Fairy-wren',
      description: 'Rich, grounded, autumnal',
      accent: Color(0xFFAA7853),
      accent2: Color(0xFF4F3321),
      swatches: [Color(0xFFB03F05), Color(0xFFAA7853), Color(0xFF4F3321)],
    ),
    AppTheme(
      id: 'cassowary',
      name: 'Cassowary',
      description: 'Bold, dark, dramatic',
      accent: Color(0xFFBDA14D),
      accent2: Color(0xFFD5114E),
      swatches: [Color(0xFF0169C4), Color(0xFFBDA14D), Color(0xFFD5114E)],
    ),
    AppTheme(
      id: 'yellow_robin',
      name: 'Eastern Yellow Robin',
      description: 'Soft, sunny, gentle',
      accent: Color(0xFFE19E00),
      accent2: Color(0xFF85773A),
      swatches: [Color(0xFF979EB9), Color(0xFFE19E00), Color(0xFF85773A)],
    ),
    AppTheme(
      id: 'galah',
      name: 'Galah',
      description: 'Soft, relaxed, playful',
      accent: Color(0xFFE9A7BB),
      accent2: Color(0xFF4C5766),
      swatches: [Color(0xFFD05478), Color(0xFFE9A7BB), Color(0xFF4C5766)],
    ),
    AppTheme(
      id: 'blue_winged_kookaburra',
      name: 'Blue-winged Kookaburra',
      description: 'Cool, vivid, striking',
      accent: Color(0xFF0B7595),
      accent2: Color(0xFFB5EFFB),
      swatches: [Color(0xFFAD8D9F), Color(0xFF0B7595), Color(0xFFB5EFFB)],
    ),
  ];

  static AppTheme byId(String id) =>
      all.firstWhere((t) => t.id == id, orElse: () => all.first);

  static bool exists(String id) => all.any((t) => t.id == id);

  /// Resolves the chosen theme + appearance mode into a concrete palette.
  /// The default Talk theme in dark mode returns the original hand-tuned
  /// palette verbatim so it is pixel-identical to the historical look.
  static AppPalette resolve(
    String id,
    AppearanceMode mode,
    Brightness platformBrightness,
  ) {
    final brightness = switch (mode) {
      AppearanceMode.light => Brightness.light,
      AppearanceMode.dark => Brightness.dark,
      AppearanceMode.system => platformBrightness,
    };
    if (id == defaultId && brightness == Brightness.dark) return _talkDark;
    return byId(id).palette(brightness);
  }
}

/// The currently selected theme id and appearance mode, used to drive a single
/// [ValueListenableBuilder] above the [MaterialApp].
@immutable
class AppearanceState {
  const AppearanceState(this.themeId, this.mode);
  final String themeId;
  final AppearanceMode mode;
}

/// Centralised design tokens for the Talk dashboard.
///
/// These forward to the active [AppPalette]; assigning [active] and rebuilding
/// the widget tree re-skins the entire app.
class AppColors {
  AppColors._();

  /// The palette every token below reads from. Defaults to the original Talk
  /// dark palette so colours are valid before the first theme is resolved.
  static AppPalette active = _talkDark;

  static Color get bg => active.bg;
  static Color get sidebar => active.sidebar;
  static Color get topbar => active.topbar;
  static Color get surface => active.surface;
  static Color get surfaceAlt => active.surfaceAlt;
  static Color get surfaceHover => active.surfaceHover;

  static Color get border => active.border;
  static Color get borderSubtle => active.borderSubtle;

  static Color get cyan => active.cyan;
  static Color get cyanBright => active.cyanBright;
  static Color get violet => active.violet;
  static Color get green => active.green;
  static Color get red => active.red;
  static Color get amber => active.amber;

  static Color get text => active.text;
  static Color get textDim => active.textDim;
  static Color get textFaint => active.textFaint;

  static LinearGradient get accentGradient => active.accentGradient;
  static LinearGradient get violetGradient => active.violetGradient;
}

ThemeData buildAppTheme(AppPalette palette, String fontName) {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: palette.cyan,
        brightness: palette.brightness,
      ).copyWith(
        surface: palette.surface,
        primary: palette.cyan,
        onSurface: palette.text,
      );

  final typography = Typography.material2021(platform: TargetPlatform.linux);
  final base =
      (palette.brightness == Brightness.dark
              ? typography.white
              : typography.black)
          .apply(bodyColor: palette.text, displayColor: palette.text);

  final textTheme = AppFonts.textTheme(fontName, base);

  return ThemeData(
    useMaterial3: true,
    brightness: palette.brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: palette.bg,
    // Apply the selected family globally so every surface — headings, text
    // fields, dropdowns, dialogs, snackbars — uses it, not only the widgets
    // that read the text theme.
    fontFamily: textTheme.bodyMedium?.fontFamily,
    fontFamilyFallback: textTheme.bodyMedium?.fontFamilyFallback,
    textTheme: textTheme,
    primaryTextTheme: textTheme,
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: palette.border),
      ),
      textStyle: TextStyle(color: palette.text, fontSize: 12),
    ),
    // Snackbars sit on the dark surface colour, so force matching content text
    // (the Material default was nearly invisible).
    snackBarTheme: SnackBarThemeData(
      backgroundColor: palette.surfaceAlt,
      contentTextStyle: TextStyle(color: palette.text, fontSize: 13.5),
      actionTextColor: palette.cyan,
      behavior: SnackBarBehavior.floating,
    ),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(palette.border.withValues(alpha: 0.9)),
      thickness: const WidgetStatePropertyAll(6),
      radius: const Radius.circular(8),
    ),
  );
}

/// Reusable text styles. Getters (not consts) so they track the active palette.
class AppText {
  AppText._();

  static TextStyle get label => TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.1,
    color: AppColors.textDim,
  );

  static TextStyle get mono =>
      AppFonts.mono(TextStyle(fontSize: 13, color: AppColors.text));
}
