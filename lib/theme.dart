import 'package:flutter/material.dart';

import 'fonts.dart';

/// Centralised design tokens for the Talk dashboard.
class AppColors {
  // Backgrounds.
  static const bg = Color(0xFF080A0F); // app canvas
  static const sidebar = Color(0xFF0B0E14);
  static const topbar = Color(0xFF0B0E14);
  static const surface = Color(0xFF11151D); // cards
  static const surfaceAlt = Color(0xFF161B25); // inner tiles / inputs
  static const surfaceHover = Color(0xFF1A2029);

  // Lines.
  static const border = Color(0xFF1E2530);
  static const borderSubtle = Color(0xFF161C26);

  // Accents.
  static const cyan = Color(0xFF2DD6E0); // primary accent / buttons
  static const cyanBright = Color(0xFF34E3E8);
  static const violet = Color(0xFFB694F6); // secondary stats
  static const green = Color(0xFF34D399);
  static const red = Color(0xFFFB6F84);
  static const amber = Color(0xFFFBBF24);

  // Text.
  static const text = Color(0xFFE7EBF2);
  static const textDim = Color(0xFF98A2B3);
  static const textFaint = Color(0xFF64707F);

  static const accentGradient = LinearGradient(
    colors: [Color(0xFF2DE0DA), Color(0xFF38C7E8)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const violetGradient = LinearGradient(
    colors: [Color(0xFFB694F6), Color(0xFF7C6CF0)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

ThemeData buildAppTheme(String fontName) {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.cyan,
    brightness: Brightness.dark,
  ).copyWith(surface: AppColors.surface, primary: AppColors.cyan);

  final base = Typography.material2021(
    platform: TargetPlatform.linux,
  ).white.apply(bodyColor: AppColors.text, displayColor: AppColors.text);

  final textTheme = AppFonts.textTheme(fontName, base);

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.bg,
    // Apply the selected family globally so every surface — headings, text
    // fields, dropdowns, dialogs, snackbars — uses it, not only the widgets
    // that read the text theme.
    fontFamily: textTheme.bodyMedium?.fontFamily,
    fontFamilyFallback: textTheme.bodyMedium?.fontFamilyFallback,
    textTheme: textTheme,
    primaryTextTheme: textTheme,
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      textStyle: const TextStyle(color: AppColors.text, fontSize: 12),
    ),
    // Snackbars sit on the dark surface colour, so force light content text
    // (the Material default is dark and was nearly invisible).
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: AppColors.surfaceAlt,
      contentTextStyle: TextStyle(color: AppColors.text, fontSize: 13.5),
      actionTextColor: AppColors.cyan,
      behavior: SnackBarBehavior.floating,
    ),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(
        AppColors.border.withValues(alpha: 0.9),
      ),
      thickness: const WidgetStatePropertyAll(6),
      radius: const Radius.circular(8),
    ),
  );
}

/// Reusable text styles.
class AppText {
  static const label = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.1,
    color: AppColors.textDim,
  );
  static final TextStyle mono = AppFonts.mono(
    const TextStyle(fontSize: 13, color: AppColors.text),
  );
}
