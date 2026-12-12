import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

import '../models.dart';

/// Classement Swiss Super League (table wikitable de la page Wikipedia EN).
class SuperLeagueService {
  static const _endpoint = 'https://en.wikipedia.org/w/api.php';

  static const _headers = {
    'User-Agent':
        'SalonKiosk/1.0 (salon mural; +https://github.com/Benjamin4567/salon)',
    'Accept': 'application/json',
  };

  http.Client? _client;

  /// Client HTTP forcé en IPv4 : le Pi résout souvent AAAA Wikipedia
  /// alors que la route IPv6 est HS → timeouts / Network unreachable.
  http.Client get _http {
    final existing = _client;
    if (existing != null) return existing;
    final io = HttpClient()
      ..userAgent = _headers['User-Agent']!
      ..connectionTimeout = const Duration(seconds: 15);
    io.connectionFactory = (uri, proxyHost, proxyPort) async {
      if (proxyHost != null) {
        return Socket.startConnect(proxyHost, proxyPort ?? 80);
      }
      final addrs = await InternetAddress.lookup(
        uri.host,
        type: InternetAddressType.IPv4,
      );
      if (addrs.isEmpty) {
        throw SocketException('No IPv4 address for ${uri.host}');
      }
      return Socket.startConnect(addrs.first, uri.port);
    };
    return _client = IOClient(io);
  }

  /// Saison "2026–27" (tiret demi-cadratin U+2013). Juillet → nouvelle saison.
  static String seasonLabel([DateTime? now, int offset = 0]) {
    final n = now ?? DateTime.now();
    final start = (n.month >= 7 ? n.year : n.year - 1) + offset;
    final end = (start + 1) % 100;
    return '$start\u2013${end.toString().padLeft(2, '0')}';
  }

  /// Titre de page, ex. `2026–27_Swiss_Super_League`.
  static String pageTitle(String season) => '${season}_Swiss_Super_League';

  Future<List<NlStandingRow>> fetchStandings() async {
    final seasons = [seasonLabel(), seasonLabel(null, -1)];
    Object? lastError;
    for (final season in seasons) {
      try {
        final rows = await _fetchSeason(season);
        if (rows.isNotEmpty) return rows;
        lastError = StateError('Super League $season: table vide');
      } catch (error) {
        lastError = error;
      }
    }
    throw lastError ?? StateError('Super League: classement indisponible');
  }

  Future<List<NlStandingRow>> _fetchSeason(String season) async {
    // Uri.https encode le tiret demi-cadratin en %E2%80%93.
    final uri = Uri.parse(_endpoint).replace(queryParameters: {
      'action': 'parse',
      'page': pageTitle(season),
      'prop': 'text',
      'format': 'json',
      'formatversion': '2',
    });
    String body;
    try {
      final response =
          await _http.get(uri, headers: _headers).timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) {
        throw StateError('Super League HTTP ${response.statusCode}');
      }
      body = utf8.decode(response.bodyBytes);
    } catch (error) {
      // Sur le Pi, Dart tombe souvent sur AAAA HS → fallback curl -4.
      if (!Platform.isLinux) rethrow;
      body = await _curlIpv4(uri);
      if (body.isEmpty) throw error;
    }
    final decoded = jsonDecode(body);
    final html = decoded is Map && decoded['parse'] is Map
        ? (decoded['parse'] as Map)['text']?.toString()
        : null;
    if (html == null || html.isEmpty) {
      throw StateError('Super League $season: page introuvable');
    }
    return parseStandings(html);
  }

  Future<String> _curlIpv4(Uri uri) async {
    final result = await Process.run(
      'curl',
      [
        '-4',
        '-sS',
        '-L',
        '--max-time',
        '25',
        '-A',
        _headers['User-Agent']!,
        '-H',
        'Accept: application/json',
        uri.toString(),
      ],
    ).timeout(const Duration(seconds: 30));
    if (result.exitCode != 0) {
      throw StateError('Super League curl: ${result.stderr}');
    }
    final out = result.stdout;
    if (out is String) return out;
    if (out is List<int>) return utf8.decode(out);
    return '$out';
  }

  /// Extrait le classement depuis le HTML de la page.
  List<NlStandingRow> parseStandings(String html) {
    final tables = RegExp(r'<table[\s\S]*?</table>', caseSensitive: false)
        .allMatches(html);
    for (final t in tables) {
      final table = t.group(0)!;
      if (!table.contains('Pld') || !table.contains('Pts')) continue;
      final rows = _parseTable(table);
      if (rows.length >= 6) return rows;
    }
    return const [];
  }

  List<NlStandingRow> _parseTable(String table) {
    final trRe = RegExp(r'<tr[\s\S]*?</tr>', caseSensitive: false);
    final cellRe = RegExp(r'<t[dh][^>]*>([\s\S]*?)</t[dh]>', caseSensitive: false);

    int? colPld, colGd, colPts, colTeam, colPos;
    final out = <NlStandingRow>[];

    for (final tr in trRe.allMatches(table)) {
      final cells = [
        for (final c in cellRe.allMatches(tr.group(0)!)) _clean(c.group(1)!),
      ];
      if (cells.isEmpty) continue;

      if (colPts == null) {
        // Ligne d'en-tête.
        final pld = cells.indexOf('Pld');
        final pts = cells.indexOf('Pts');
        if (pld >= 0 && pts >= 0) {
          colPld = pld;
          colPts = pts;
          colPos = cells.contains('Pos') ? cells.indexOf('Pos') : 0;
          colTeam = cells.contains('Team') ? cells.indexOf('Team') : 1;
          final gd = cells.indexOf('GD');
          colGd = gd >= 0 ? gd : null;
        }
        continue;
      }

      final needed = [colPld!, colPts, colTeam!, colPos!];
      if (cells.length <= needed.reduce((a, b) => a > b ? a : b)) continue;
      final rank = int.tryParse(cells[colPos]);
      final name = _teamName(cells[colTeam]);
      if (rank == null || name.isEmpty) continue;
      final gd = colGd != null && colGd < cells.length ? _signedInt(cells[colGd]) : 0;
      out.add(
        NlStandingRow(
          rank: rank,
          teamId: name,
          name: name,
          shortName: name,
          gamesPlayed: int.tryParse(cells[colPld]) ?? 0,
          points: int.tryParse(cells[colPts]) ?? 0,
          goalDiff: gd,
          isLausanne: name.toLowerCase().contains('lausanne'),
        ),
      );
    }
    out.sort((a, b) => a.rank.compareTo(b.rank));
    return out;
  }

  static String _teamName(String raw) =>
      raw.replaceAll(RegExp(r'\s*\((?:C|P|R|O)\)\s*$'), '').trim();

  static int _signedInt(String s) {
    final v = s.replaceAll('\u2212', '-').replaceAll('\u2013', '-').replaceAll('+', '').trim();
    return int.tryParse(v) ?? 0;
  }

  /// Retire refs wiki `[a]`, balises HTML, entités ; normalise les espaces.
  static String _clean(String html) {
    var s = html.replaceAll(
      RegExp(r'<sup[\s\S]*?</sup>', caseSensitive: false),
      '',
    );
    s = s.replaceAll(RegExp(r'<[^>]*>'), '');
    s = _decodeEntities(s);
    s = s.replaceAll(RegExp(r'\[[a-zA-Z0-9]{1,3}\]'), '');
    return s.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static String _decodeEntities(String s) {
    const named = {
      '&amp;': '&',
      '&lt;': '<',
      '&gt;': '>',
      '&quot;': '"',
      '&apos;': "'",
      '&nbsp;': ' ',
      '&minus;': '\u2212',
      '&ndash;': '\u2013',
    };
    var out = s;
    named.forEach((k, v) => out = out.replaceAll(k, v));
    out = out.replaceAllMapped(RegExp(r'&#(\d+);'), (m) {
      final code = int.tryParse(m.group(1)!);
      return code == null ? m.group(0)! : String.fromCharCode(code);
    });
    out = out.replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (m) {
      final code = int.tryParse(m.group(1)!, radix: 16);
      return code == null ? m.group(0)! : String.fromCharCode(code);
    });
    return out;
  }
}
