import 'package:flutter/material.dart';

/// Thèmes visuels pour titres d’événements (accueil uniquement).
enum EventThemeKind {
  none,
  christmas,
  birthday,
  wedding,
  valentine,
}

class EventTheme {
  const EventTheme(this.kind);

  final EventThemeKind kind;

  static EventTheme detect(String title) {
    final n = _normalize(title);
    if (n.isEmpty) return const EventTheme(EventThemeKind.none);

    if (_matchesAny(n, const [
      'noel',
      'christmas',
      'xmas',
      'sapin',
      'reveillon',
      'marche de noel',
      'marche-de-noel',
    ])) {
      return const EventTheme(EventThemeKind.christmas);
    }
    if (_matchesAny(n, const [
      'anniversaire',
      'anniv',
      'birthday',
      'bday',
      'joyeux anniversaire',
    ])) {
      return const EventTheme(EventThemeKind.birthday);
    }
    if (_matchesAny(n, const [
      'mariage',
      'wedding',
      'noces',
    ])) {
      return const EventTheme(EventThemeKind.wedding);
    }
    if (_matchesAny(n, const [
      'saint valentin',
      'st valentin',
      'valentine',
      'valentines',
    ])) {
      return const EventTheme(EventThemeKind.valentine);
    }
    return const EventTheme(EventThemeKind.none);
  }

  bool get isSpecial => kind != EventThemeKind.none;

  /// Icône Material (les emoji Unicode affichent des □ sur le Pi).
  IconData? get icon => switch (kind) {
        EventThemeKind.christmas => Icons.park_rounded,
        EventThemeKind.birthday => Icons.cake_rounded,
        EventThemeKind.wedding => Icons.diamond_rounded,
        EventThemeKind.valentine => Icons.favorite_rounded,
        EventThemeKind.none => null,
      };

  Color? get iconColor => switch (kind) {
        EventThemeKind.christmas => const Color(0xFFFFD27A),
        EventThemeKind.birthday => const Color(0xFFFFB347),
        EventThemeKind.wedding => const Color(0xFFF0D9B5),
        EventThemeKind.valentine => const Color(0xFFFF8AB5),
        EventThemeKind.none => null,
      };

  static String _normalize(String raw) {
    final lower = raw.toLowerCase().trim();
    if (lower.isEmpty) return '';
    const map = {
      'à': 'a',
      'â': 'a',
      'ä': 'a',
      'á': 'a',
      'å': 'a',
      'ç': 'c',
      'é': 'e',
      'è': 'e',
      'ê': 'e',
      'ë': 'e',
      'í': 'i',
      'ì': 'i',
      'î': 'i',
      'ï': 'i',
      'ñ': 'n',
      'ó': 'o',
      'ò': 'o',
      'ô': 'o',
      'ö': 'o',
      'ú': 'u',
      'ù': 'u',
      'û': 'u',
      'ü': 'u',
      'ÿ': 'y',
      'œ': 'oe',
      'æ': 'ae',
    };
    final buf = StringBuffer();
    for (final r in lower.runes) {
      final ch = String.fromCharCode(r);
      buf.write(map[ch] ?? ch);
    }
    return buf.toString().replaceAll(RegExp(r'[^a-z0-9\s-]'), ' ');
  }

  static bool _matchesAny(String haystack, List<String> needles) {
    for (final n in needles) {
      if (n.contains(' ')) {
        if (haystack.contains(n)) return true;
      } else {
        // Mot entier pour éviter "anniv" dans un autre mot trop large,
        // mais "anniv" / "noel" / "bday" restent courts et voulus.
        final re = RegExp('(?:^|[^a-z0-9])$n(?:[^a-z0-9]|\$)');
        if (re.hasMatch(haystack)) return true;
      }
    }
    return false;
  }
}
