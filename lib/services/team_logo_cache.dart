import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

/// Cache disque des logos d’équipes (téléchargés une fois depuis l’URL API).
class TeamLogoCache {
  TeamLogoCache._();

  static const assetDir = 'assets/logos';
  static const cacheDirs = [
    '/var/lib/salon/logos',
    '/opt/salon/logos',
    'logos',
  ];

  static const _wikiUa = 'SalonKiosk/1.0 (local mural; team logos)';

  static final Map<String, ImageProvider> _memory = {};
  static final Map<String, Future<ImageProvider?>> _inflight = {};
  /// Cache des URL Wikipedia résolues (`''` = pas trouvé).
  static final Map<String, String> _wikiUrlBySlug = {};

  /// Clé cache / disque — équipes nationales (ESPN) isolées des clubs.
  static String cacheKey(String teamName, [String? remoteUrl]) {
    final url = (remoteUrl ?? '').trim().toLowerCase();
    final country = RegExp(
      r'teamlogos/countries/500/([a-z0-9_-]+)',
    ).firstMatch(url);
    if (country != null) {
      return 'nati-${country.group(1)!}';
    }
    return slug(teamName);
  }

  static String slug(String name) {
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
      'å': 'a',
    };
    for (final e in map.entries) {
      s = s.replaceAll(e.key, e.value);
    }
    s = s.replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'-+'), '-');
    return s.replaceAll(RegExp(r'^-|-$'), '');
  }

  /// Résout un logo : mémoire → cache disque → asset bundlé → URL → Wikipedia.
  static Future<ImageProvider?> resolve({
    required String teamName,
    String? remoteUrl,
  }) {
    final key = cacheKey(teamName, remoteUrl);
    if (key.isEmpty) return Future.value(null);
    final cached = _memory[key];
    if (cached != null) return Future.value(cached);
    return _inflight.putIfAbsent(
      key,
      () => _resolveOnce(key, teamName, remoteUrl)
          .whenComplete(() => _inflight.remove(key)),
    );
  }

  /// Précharge sans bloquer l’UI (appelé après fetch des matchs).
  static void prefetch(String teamName, String? remoteUrl) {
    // ignore: discarded_futures
    resolve(teamName: teamName, remoteUrl: remoteUrl);
  }

  static Future<ImageProvider?> _resolveOnce(
    String key,
    String teamName,
    String? remoteUrl,
  ) async {
    if (!kIsWeb) {
      for (final dir in cacheDirs) {
        final file = File('$dir/$key.png');
        if (await file.exists()) {
          final bytes = await file.readAsBytes();
          if (bytes.length > 200) {
            final provider = MemoryImage(Uint8List.fromList(bytes));
            _memory[key] = provider;
            return provider;
          }
        }
      }
    }

    final assetPath = '$assetDir/$key.png';
    try {
      final data = await rootBundle.load(assetPath);
      final bytes = data.buffer.asUint8List();
      if (bytes.length > 200) {
        final provider = MemoryImage(bytes);
        _memory[key] = provider;
        if (!kIsWeb) {
          // ignore: discarded_futures
          _persist(key, bytes);
        }
        return provider;
      }
    } catch (_) {}

    final urls = <String>[];
    final primary = (remoteUrl ?? '').trim();
    if (primary.isNotEmpty) urls.add(primary);

    if (!kIsWeb) {
      final wiki = await _wikipediaLogoUrl(key, teamName);
      if (wiki != null && wiki.isNotEmpty && !urls.contains(wiki)) {
        urls.add(wiki);
      }
    }

    for (final url in urls) {
      final provider = await _download(key, url);
      if (provider != null) return provider;
    }
    return null;
  }

  static Future<ImageProvider?> _download(String key, String url) async {
    try {
      final response = await http
          .get(
            Uri.parse(url),
            headers: const {
              'User-Agent': _wikiUa,
              'Accept': 'image/*,*/*',
            },
          )
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200 || response.bodyBytes.length < 200) {
        return null;
      }
      final bytes = response.bodyBytes;
      await _persist(key, bytes);
      final provider = MemoryImage(bytes);
      _memory[key] = provider;
      return provider;
    } catch (_) {
      return null;
    }
  }

  /// Logo via Wikipedia pageimages (secours CHL / clubs hors CDN suisse).
  static Future<String?> _wikipediaLogoUrl(String key, String teamName) async {
    if (_wikiUrlBySlug.containsKey(key)) {
      final cached = _wikiUrlBySlug[key]!;
      return cached.isEmpty ? null : cached;
    }
    try {
      final exact = await _wikiPageImage(teamName);
      if (exact != null) {
        _wikiUrlBySlug[key] = exact;
        return exact;
      }

      final titles = <String>[
        ...await _wikiSearchTitles('$teamName ice hockey'),
      ];
      if (titles.isEmpty) {
        titles.addAll(await _wikiSearchTitles(teamName));
      }
      final best = _pickBestWikiTitle(teamName, titles);
      if (best != null) {
        final url = await _wikiPageImage(best);
        if (url != null) {
          _wikiUrlBySlug[key] = url;
          return url;
        }
      }
      // Essaie les autres titres qui matchent encore un peu.
      for (final title in titles.take(5)) {
        if (!_titleLooksRelated(teamName, title)) continue;
        final url = await _wikiPageImage(title);
        if (url != null) {
          _wikiUrlBySlug[key] = url;
          return url;
        }
      }
    } catch (_) {}
    _wikiUrlBySlug[key] = '';
    return null;
  }

  static Future<List<String>> _wikiSearchTitles(String query) async {
    final uri = Uri.https('en.wikipedia.org', '/w/api.php', {
      'action': 'query',
      'list': 'search',
      'srsearch': query,
      'srlimit': '8',
      'format': 'json',
    });
    final response = await http
        .get(uri, headers: const {'User-Agent': _wikiUa, 'Accept': 'application/json'})
        .timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) return const [];
    final decoded = jsonDecode(response.body);
    if (decoded is! Map) return const [];
    final queryMap = decoded['query'];
    if (queryMap is! Map) return const [];
    final search = queryMap['search'];
    if (search is! List) return const [];
    final out = <String>[];
    for (final row in search) {
      if (row is! Map) continue;
      final title = (row['title']?.toString() ?? '').trim();
      if (title.isNotEmpty) out.add(title);
    }
    return out;
  }

  static Future<String?> _wikiPageImage(String title) async {
    final uri = Uri.https('en.wikipedia.org', '/w/api.php', {
      'action': 'query',
      'titles': title,
      'prop': 'pageimages',
      'pithumbsize': '256',
      'pilicense': 'any',
      'format': 'json',
    });
    final response = await http
        .get(uri, headers: const {'User-Agent': _wikiUa, 'Accept': 'application/json'})
        .timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) return null;
    final decoded = jsonDecode(response.body);
    if (decoded is! Map) return null;
    final queryMap = decoded['query'];
    if (queryMap is! Map) return null;
    final pages = queryMap['pages'];
    if (pages is! Map) return null;
    for (final page in pages.values) {
      if (page is! Map) continue;
      final thumb = page['thumbnail'];
      if (thumb is! Map) continue;
      final source = (thumb['source']?.toString() ?? '').trim();
      if (source.startsWith('http')) {
        return source.split('?').first; // sans utm_*
      }
    }
    return null;
  }

  static String? _pickBestWikiTitle(String teamName, List<String> titles) {
    if (titles.isEmpty) return null;
    final want = _normTokens(teamName);
    String? best;
    var bestScore = 0;
    for (final title in titles) {
      if (!_titleLooksRelated(teamName, title)) continue;
      final lower = title.toLowerCase();
      // Évite les pages génériques / mauvaises (football AIK, listes, saisons).
      if (lower.contains('list of') ||
          lower.contains('season') ||
          lower.contains('fotboll') ||
          lower.contains('football')) {
        continue;
      }
      final have = _normTokens(title);
      final score = want.where(have.contains).length;
      final bonus = lower.contains('hockey') ||
              lower.contains(' aik') ||
              lower.endsWith(' aik') ||
              lower.contains(' bk') ||
              lower.startsWith('hc ')
          ? 1
          : 0;
      final total = score * 10 + bonus;
      if (total > bestScore) {
        bestScore = total;
        best = title;
      }
    }
    // Au moins un token distinctif partagé.
    if (bestScore < 10) return null;
    return best;
  }

  static bool _titleLooksRelated(String teamName, String title) {
    final want = _normTokens(teamName);
    final have = _normTokens(title);
    if (want.isEmpty || have.isEmpty) return false;
    final distinctive = want.where((t) => t.length >= 4).toList();
    if (distinctive.isEmpty) {
      return want.any(have.contains);
    }
    return distinctive.any(have.contains);
  }

  static Set<String> _normTokens(String raw) {
    var s = raw.toLowerCase();
    const map = {
      'ä': 'a',
      'ö': 'o',
      'ü': 'u',
      'å': 'a',
      'é': 'e',
      'è': 'e',
      'ê': 'e',
      'à': 'a',
      'â': 'a',
      'î': 'i',
      'ï': 'i',
      'ô': 'o',
      'ù': 'u',
      'û': 'u',
      'ç': 'c',
    };
    for (final e in map.entries) {
      s = s.replaceAll(e.key, e.value);
    }
    final stop = {
      'hc',
      'fc',
      'if',
      'bk',
      'sc',
      'the',
      'and',
      'hockey',
      'club',
      'ice',
      'team',
    };
    return s
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .split(' ')
        .where((t) => t.length >= 2 && !stop.contains(t))
        .toSet();
  }

  static Future<void> _persist(String key, List<int> bytes) async {
    for (final dirPath in cacheDirs) {
      try {
        final dir = Directory(dirPath);
        if (!await dir.exists()) {
          await dir.create(recursive: true);
        }
        final file = File('${dir.path}/$key.png');
        await file.writeAsBytes(bytes, flush: true);
        return;
      } catch (_) {
        // Essaie le dossier suivant (ex. /var/lib non accessible).
      }
    }
  }
}
