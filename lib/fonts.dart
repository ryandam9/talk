import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Registry of selectable interface fonts.
///
/// Fonts are pulled at runtime by `google_fonts` (and cached). To add a new
/// font in the future, simply add its Google Fonts family name to [available] —
/// it is picked up by the Configuration picker and applied automatically.
///
/// Note: proprietary families that are not on the Google Fonts API (e.g.
/// "Google Sans") cannot be fetched; [textTheme] falls back to the base font
/// for any family google_fonts does not recognise.
class AppFonts {
  static const String defaultFont = 'Roboto';

  static const List<String> available = [
    'Roboto',
    'Roboto Condensed',
    'Google Sans',
  ];

  /// Families bundled as app assets (declared in pubspec.yaml) rather than
  /// fetched via the Google Fonts API.
  static const Set<String> _bundled = {'Google Sans'};

  /// Resolves [name] to a [TextTheme] derived from [base], applying the chosen
  /// font where available.
  static TextTheme textTheme(String name, TextTheme base) {
    if (_bundled.contains(name)) {
      return base.apply(fontFamily: name);
    }
    try {
      return GoogleFonts.getTextTheme(name, base);
    } catch (_) {
      // Unknown / unavailable family — keep the base font rather than crash.
      return base;
    }
  }

  static String normalize(String? name) =>
      (name != null && available.contains(name)) ? name : defaultFont;

  /// Fixed-width family for timestamps, durations, secrets and log bodies.
  /// Returns [style] rendered in Overpass Mono (fetched + cached by
  /// google_fonts), falling back to the platform monospace font if it cannot
  /// be loaded.
  static TextStyle mono([TextStyle? style]) {
    try {
      return GoogleFonts.overpassMono(textStyle: style);
    } catch (_) {
      return (style ?? const TextStyle()).copyWith(fontFamily: 'monospace');
    }
  }
}
