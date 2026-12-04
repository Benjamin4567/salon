import 'package:flutter/painting.dart';

/// Portraits Gottéron 26/27 (assets locaux, fond retiré).
class FribourgPlayerPhotos {
  FribourgPlayerPhotos._();

  static const assetDir = 'assets/players/fribourg';

  /// slug → fichier (sans extension).
  static const Map<String, String> bySlug = {
    'loic-galley': 'loic-galley',
    'ludovic-waeber': 'ludovic-waeber',
    'elijah-neuenschwander': 'elijah-neuenschwander',
    'michael-kapla': 'michael-kapla',
    'simon-seiler': 'simon-seiler',
    'benoit-jecker': 'benoit-jecker',
    'patrik-nemeth': 'patrik-nemeth',
    'william-worge-kreu': 'william-worge-kreu',
    'alessio-guignard': 'alessio-guignard',
    'yannick-rathgeb': 'yannick-rathgeb',
    'ludvig-johnson': 'ludvig-johnson',
    'maximilian-streule': 'maximilian-streule',
    'andrea-glauser': 'andrea-glauser',
    'marcus-sorensen': 'marcus-sorensen',
    'lucas-hedlund': 'lucas-hedlund',
    'henrik-borgstrom': 'henrik-borgstrom',
    'christoph-bertschy': 'christoph-bertschy',
    'samuel-walser': 'samuel-walser',
    'anthony-richard': 'anthony-richard',
    'kevin-nicolet': 'kevin-nicolet',
    'jamiro-reber': 'jamiro-reber',
    'jonas-taibel': 'jonas-taibel',
    'yannik-boppart': 'yannik-boppart',
    'sandro-schmid': 'sandro-schmid',
    'thierry-schild': 'thierry-schild',
    'jan-dorthe': 'jan-dorthe',
    'jacob-de-la-rose': 'jacob-de-la-rose',
    'nathan-marchon': 'nathan-marchon',
  };

  static String slugify(String name) {
    var s = name.trim().toLowerCase();
    const map = {
      'ä': 'a',
      'ö': 'o',
      'ü': 'u',
      'à': 'a',
      'â': 'a',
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

  /// Résout un portrait depuis un nom (« Christoph BERTSCHY », « C. Bertschy », …).
  static AssetImage? resolve(String? scorerName) {
    final raw = (scorerName ?? '').trim();
    if (raw.isEmpty) return null;

    final full = slugify(raw);
    final file = bySlug[full];
    if (file != null) {
      return AssetImage('$assetDir/$file.png');
    }

    // « C. Bertschy » / « Christoph Bertschy » → match sur le nom de famille
    final parts = full.split('-').where((p) => p.length > 1).toList();
    if (parts.isEmpty) return null;
    final last = parts.last;
    for (final e in bySlug.entries) {
      if (e.key == last || e.key.endsWith('-$last') || e.key.contains(last)) {
        // Préfère match exact sur le dernier token
        if (e.key.split('-').last == last) {
          return AssetImage('$assetDir/${e.value}.png');
        }
      }
    }
    for (final e in bySlug.entries) {
      if (e.key.contains(last) && last.length >= 4) {
        return AssetImage('$assetDir/${e.value}.png');
      }
    }
    return null;
  }
}
