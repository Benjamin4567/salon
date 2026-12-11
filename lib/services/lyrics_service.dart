import 'dart:convert';

import 'package:http/http.dart' as http;

class LyricsLine {
  const LyricsLine({required this.timeMs, required this.text});
  final int timeMs;
  final String text;
}

class LyricsResult {
  const LyricsResult({
    required this.lines,
    required this.synced,
    this.source = 'lrclib',
  });

  final List<LyricsLine> lines;
  final bool synced;
  final String source;

  bool get isEmpty => lines.isEmpty;
}

/// Paroles via LRCLIB (gratuit, sans clé) — synced LRC quand dispo.
class LyricsService {
  LyricsService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static const _ua = 'SalonMural/0.4.6 (https://github.com/Benjamin4567/salon)';

  final Map<String, LyricsResult?> _cache = {};

  String _key(String title, String artist, int? durationSec) =>
      '${title.trim().toLowerCase()}|${artist.trim().toLowerCase()}|${durationSec ?? 0}';

  Future<LyricsResult?> fetch({
    required String title,
    required String artist,
    String? album,
    int? durationMs,
  }) async {
    final t = title.trim();
    final a = artist.trim();
    if (t.isEmpty) return null;
    final durationSec =
        durationMs != null && durationMs > 0 ? (durationMs / 1000).round() : null;
    final cacheKey = _key(t, a, durationSec);
    if (_cache.containsKey(cacheKey)) return _cache[cacheKey];

    try {
      LyricsResult? result;
      if (durationSec != null) {
        result = await _getExact(
          title: t,
          artist: a.split(',').first.trim(),
          album: album,
          durationSec: durationSec,
        );
      }
      result ??= await _search(title: t, artist: a);
      _cache[cacheKey] = result;
      return result;
    } catch (_) {
      _cache[cacheKey] = null;
      return null;
    }
  }

  Future<LyricsResult?> _getExact({
    required String title,
    required String artist,
    String? album,
    required int durationSec,
  }) async {
    final q = <String, String>{
      'track_name': title,
      'artist_name': artist,
      'duration': '$durationSec',
    };
    if ((album ?? '').trim().isNotEmpty) q['album_name'] = album!.trim();
    final uri = Uri.https('lrclib.net', '/api/get', q);
    final res = await _client
        .get(uri, headers: {'User-Agent': _ua, 'Accept': 'application/json'})
        .timeout(const Duration(seconds: 10));
    if (res.statusCode == 404) return null;
    if (res.statusCode >= 300) return null;
    return _fromJson(jsonDecode(res.body));
  }

  Future<LyricsResult?> _search({
    required String title,
    required String artist,
  }) async {
    final q = '$artist $title'.trim();
    final uri = Uri.https('lrclib.net', '/api/search', {'q': q});
    final res = await _client
        .get(uri, headers: {'User-Agent': _ua, 'Accept': 'application/json'})
        .timeout(const Duration(seconds: 10));
    if (res.statusCode >= 300) return null;
    final list = jsonDecode(res.body);
    if (list is! List || list.isEmpty) return null;
    Map<String, dynamic>? best;
    for (final raw in list) {
      if (raw is! Map) continue;
      final m = Map<String, dynamic>.from(raw);
      final synced = '${m['syncedLyrics'] ?? ''}'.trim();
      final plain = '${m['plainLyrics'] ?? ''}'.trim();
      if (synced.isEmpty && plain.isEmpty) continue;
      best = m;
      if (synced.isNotEmpty) break;
    }
    if (best == null) return null;
    return _fromJson(best);
  }

  LyricsResult? _fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final m = Map<String, dynamic>.from(raw);
    final synced = '${m['syncedLyrics'] ?? ''}'.trim();
    if (synced.isNotEmpty) {
      final lines = parseLrc(synced);
      if (lines.isNotEmpty) {
        return LyricsResult(lines: lines, synced: true);
      }
    }
    final plain = '${m['plainLyrics'] ?? ''}'.trim();
    if (plain.isEmpty) return null;
    final lines = plain
        .split(RegExp(r'\r?\n'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .map((s) => LyricsLine(timeMs: 0, text: s))
        .toList();
    if (lines.isEmpty) return null;
    return LyricsResult(lines: lines, synced: false);
  }

  /// Parse LRC `[mm:ss.xx] texte`.
  static List<LyricsLine> parseLrc(String lrc) {
    final re = RegExp(r'\[(\d{1,2}):(\d{2})(?:\.(\d{1,3}))?\](.*)');
    final out = <LyricsLine>[];
    for (final line in lrc.split(RegExp(r'\r?\n'))) {
      final m = re.firstMatch(line.trim());
      if (m == null) continue;
      final min = int.tryParse(m.group(1)!) ?? 0;
      final sec = int.tryParse(m.group(2)!) ?? 0;
      var frac = m.group(3) ?? '0';
      if (frac.length == 1) frac = '${frac}00';
      if (frac.length == 2) frac = '${frac}0';
      final ms = int.tryParse(frac.padRight(3, '0').substring(0, 3)) ?? 0;
      final text = (m.group(4) ?? '').trim();
      if (text.isEmpty) continue;
      out.add(LyricsLine(timeMs: min * 60000 + sec * 1000 + ms, text: text));
    }
    out.sort((a, b) => a.timeMs.compareTo(b.timeMs));
    return out;
  }
}
