import 'package:flutter/material.dart';

/// Direction maquette : verre bleu-nuit sur fond photo coucher de soleil.
class SalonTheme {
  static const Color bg = Color(0xFF0A0E16);
  static const Color bgMid = Color(0xFF101722);
  static const Color bgElevated = Color(0xFF182231);
  static const Color bgSoft = Color(0xFF1E2A3C);
  static const Color line = Color(0xFF3A4658);
  static const Color lineSoft = Color(0xFF2A3444);
  static const Color sand = Color(0xFFB8C9E0);
  static const Color sandDim = Color(0xFF8A9BB0);
  static const Color sandDeep = Color(0xFF5C6B80);
  static const Color text = Color(0xFFF2F5FA);
  static const Color muted = Color(0xFF9AA8BA);
  static const Color on = Color(0xFF8FCF9A);
  static const Color off = Color(0xFF2A3340);
  static const Color danger = Color(0xFFE57373);
  static const Color amberGlow = Color(0xFF6EA8FF);
  static const Color surfaceDanger = Color(0xFF3A2428);
  /// Fond tuile allumée — assez distinct du bleu « éteint ».
  static const Color surfaceOn = Color(0xFF2A4A28);
  static const Color accentLine = Color(0x336EA8FF);
  static const Color accent = Color(0xFF6EA8FF);
  static const Color glass = Color(0xCC121A28);
  static const Color glassBorder = Color(0x22FFFFFF);
  static const Color tagFamille = Color(0xFF7CB342);

  static const String displayFont = 'Outfit';
  static const String uiFont = 'DMSans';

  /// Polices système (Pi) pour emoji / glyphes manquants.
  static const List<String> fontFallbacks = [
    'Noto Color Emoji',
    'Noto Emoji',
    'Noto Sans',
    'DejaVu Sans',
  ];

  static const BorderRadius radiusLg = BorderRadius.all(Radius.circular(22));
  static const BorderRadius radiusMd = BorderRadius.all(Radius.circular(16));
  static const BorderRadius radiusSm = BorderRadius.all(Radius.circular(12));

  static List<BoxShadow> get softLift => [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.35),
          blurRadius: 24,
          offset: const Offset(0, 10),
        ),
      ];

  static TextStyle display({
    double fontSize = 88,
    FontWeight fontWeight = FontWeight.w200,
    double? letterSpacing = -3.5,
    double height = 0.92,
    Color color = text,
  }) =>
      TextStyle(
        fontFamily: displayFont,
        fontFamilyFallback: fontFallbacks,
        fontSize: fontSize,
        fontWeight: fontWeight,
        letterSpacing: letterSpacing,
        height: height,
        color: color,
      );

  static TextStyle ui({
    double fontSize = 15,
    FontWeight fontWeight = FontWeight.w400,
    double? letterSpacing,
    double? height,
    Color color = text,
  }) =>
      TextStyle(
        fontFamily: uiFont,
        fontFamilyFallback: fontFallbacks,
        fontSize: fontSize,
        fontWeight: fontWeight,
        letterSpacing: letterSpacing,
        height: height,
        color: color,
      );

  static ThemeData get dark {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bg,
      colorScheme: const ColorScheme.dark(
        primary: accent,
        secondary: sand,
        surface: bgElevated,
        error: danger,
      ),
      fontFamily: uiFont,
    );
    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: text,
        displayColor: text,
        fontFamily: uiFont,
      ),
    );
  }
}
