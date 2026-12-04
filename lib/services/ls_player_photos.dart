import 'package:flutter/painting.dart';

/// Portraits 1ère équipe Lausanne-Sport (assets locaux, fond retiré).
class LsPlayerPhotos {
  LsPlayerPhotos._();

  static const assetDir = 'assets/players/ls';

  /// slug → fichier (sans extension).
  static const Map<String, String> bySlug = {
    'thomas-castella': 'thomas-castella',
    'emilien-grosso': 'emilien-grosso',
    'melvin-mastil': 'melvin-mastil',
    'brandon-soppy': 'brandon-soppy',
    'tyler-fredricson': 'tyler-fredricson',
    'etienne-youtte-kinkoue': 'etienne-youtte-kinkoue',
    'etienne-youte-kinkoue': 'etienne-youtte-kinkoue',
    'dircssi-ngonzo': 'dircssi-ngonzo',
    'theo-bergvall': 'theo-bergvall',
    'morgan-poaty': 'morgan-poaty',
    'hamza-abdallah': 'hamza-abdallah',
    'thomas-cordier': 'thomas-cordier',
    'nicolas-cozza': 'nicolas-cozza',
    'karim-sow': 'karim-sow',
    'abdou-karim-sow': 'karim-sow',
    'olivier-custodio': 'olivier-custodio',
    'nicky-beloko': 'nicky-beloko',
    'beyatt-lekoueiry': 'beyatt-lekoueiry',
    'souleymane-ndiaye': 'souleymane-ndiaye',
    'sekou-kone': 'sekou-kone',
    'koba-koindredi': 'koba-koindredi',
    'florent-mollet': 'florent-mollet',
    'alban-ajdini': 'alban-ajdini',
    'enzo-molebe': 'enzo-molebe',
    'nathan-butler-oyedeji': 'nathan-butler-oyedeji',
    'seydou-traore': 'seydou-traore',
    'ibrahim-bah-mendes': 'ibrahim-bah-mendes',
    'levy-nene': 'levy-nene',
    'omar-janneh': 'omar-janneh',
  };

  static String slugify(String name) {
    var s = name.trim().toLowerCase();
    const map = {
      'ä': 'a',
      'ö': 'o',
      'ü': 'u',
      'à': 'a',
      'â': 'a',
      'á': 'a',
      'é': 'e',
      'è': 'e',
      'ê': 'e',
      'ë': 'e',
      'î': 'i',
      'ï': 'i',
      'ô': 'o',
      'ù': 'u',
      'û': 'u',
      'ç': 'c',
      'ñ': 'n',
      'ß': 'ss',
    };
    for (final e in map.entries) {
      s = s.replaceAll(e.key, e.value);
    }
    s = s.replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'-+'), '-');
    return s.replaceAll(RegExp(r'^-|-$'), '');
  }

  /// Résout un portrait depuis un nom (« Florent MOLLET », « F. Mollet », …).
  static AssetImage? resolve(String? playerName) {
    final raw = (playerName ?? '').trim();
    if (raw.isEmpty) return null;

    final full = slugify(raw);
    final file = bySlug[full];
    if (file != null) {
      return AssetImage('$assetDir/$file.png');
    }

    final parts = full.split('-').where((p) => p.length > 1).toList();
    if (parts.isEmpty) return null;
    final last = parts.last;
    for (final e in bySlug.entries) {
      if (e.key.split('-').last == last) {
        return AssetImage('$assetDir/${e.value}.png');
      }
    }
    for (final e in bySlug.entries) {
      if (e.key.contains(last) && last.length >= 4) {
        return AssetImage('$assetDir/${e.value}.png');
      }
    }
    // Prénom+nom partiels (ex. « Youté Kinkoué »)
    if (parts.length >= 2) {
      final tail = parts.sublist(parts.length - 2).join('-');
      for (final e in bySlug.entries) {
        if (e.key.endsWith(tail) || e.key.contains(tail)) {
          return AssetImage('$assetDir/${e.value}.png');
        }
      }
    }
    return null;
  }
}
