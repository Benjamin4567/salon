import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models.dart';
import 'team_logo_cache.dart';

/// Matchs du HC Fribourg-Gottéron (National League + CHL)
/// + classement National League.
class HockeyService {
  static const base = 'https://www.nationalleague.ch/api';
  static const chlLiveEvents =
      'https://www.chl.hockey/api/s3/live?q=live-events.json';
  static const teamId = HockeyMatch.frTeamId;
  static const _logoCdn =
      'https://swisshockeynews.ch/images/IMAGES/Club-Logos/Icons/teamhubs';

  static const _headers = {
    'User-Agent': 'SalonKiosk/1.0',
    'Accept': 'application/json',
  };

  /// Logos clubs NL (SHN teamhubs).
  static String logoUrlFor({
    required String name,
    String shortName = '',
  }) {
    final n = name.toLowerCase();
    final s = shortName.toUpperCase();
    String slug;
    if (n.contains('gott') || s == 'FRI' || s == 'HCFG') {
      slug = 'fribourg';
    } else if (n.contains('zug') || s == 'EVZ') {
      slug = 'zug';
    } else if (n.contains('lugano') || s == 'HCL') {
      slug = 'lugano';
    } else if (n.contains('davos') || s == 'HCD') {
      slug = 'davos';
    } else if (n.contains('bern') || s == 'SCB') {
      slug = 'bern';
    } else if (n.contains('servette') ||
        n.contains('genève') ||
        n.contains('geneve') ||
        s == 'GSHC' ||
        s == 'GEN') {
      slug = 'geneva';
    } else if (n.contains('ambr') || s == 'HCA') {
      slug = 'ambri';
    } else if (n.contains('biel') || s == 'EHCB') {
      slug = 'biel';
    } else if (n.contains('lausanne') || s == 'LHC') {
      slug = 'lausanne';
    } else if (n.contains('ajoie') || s == 'AJO') {
      slug = 'ajoie';
    } else if (n.contains('kloten') || s == 'EHCK') {
      slug = 'kloten';
    } else if (n.contains('tiger') || n.contains('langnau') || s == 'SCL') {
      slug = 'langnau';
    } else if (n.contains('rapperswil') ||
        n.contains('lakers') ||
        s == 'SCRJ') {
      slug = 'rapperswil';
    } else if (n.contains('lion') ||
        n.contains('zsc') ||
        n.contains('zürich') ||
        n.contains('zurich') ||
        s == 'ZSC') {
      slug = 'zurich';
    } else {
      slug = '';
    }
    if (slug.isEmpty) return '';
    return '$_logoCdn/$slug.png';
  }

  /// Saison NL identifiée par l'année de fin (août → juillet).
  static int seasonEndYear([DateTime? now]) {
    final n = now ?? DateTime.now();
    return n.month >= 8 ? n.year + 1 : n.year;
  }

  Future<List<HockeyMatch>> fetchFribourgGames() async {
    final nlFuture = _fetchNlGames();
    final chlFuture = _fetchChlGames();
    final nl = await nlFuture;
    List<HockeyMatch> chl = const [];
    try {
      chl = await chlFuture;
    } catch (_) {
      // CHL optionnel — on garde au moins la NL.
    }
    return pickRecentAndUpcoming([...nl, ...chl]);
  }

  Future<List<HockeyMatch>> _fetchNlGames() async {
    final uri = Uri.parse('$base/games/team/$teamId')
        .replace(queryParameters: {'season': '${seasonEndYear()}'});
    final response =
        await http.get(uri, headers: _headers).timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw StateError('NL games HTTP ${response.statusCode}');
    }
    return parseNlGames(utf8.decode(response.bodyBytes));
  }

  Future<List<HockeyMatch>> _fetchChlGames() async {
    final response = await http
        .get(
          Uri.parse(chlLiveEvents),
          headers: {
            ..._headers,
            'User-Agent':
                'SalonKiosk/1.0 (+local; Mozilla/5.0 compatible; CHL fixtures)',
            'Accept': 'application/json,text/plain,*/*',
          },
        )
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw StateError('CHL games HTTP ${response.statusCode}');
    }
    return parseChlGames(utf8.decode(response.bodyBytes));
  }

  Future<List<NlStandingRow>> fetchStandings() async {
    final season = '${seasonEndYear()}';
    // 1) Endpoint officiel (peut renvoyer [] selon la saison / phase).
    try {
      final uri = Uri.parse('$base/teams').replace(queryParameters: {
        'season': season,
        'phase': '4940', // Regular Season (metadata NL)
      });
      final response = await http
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 15));
      if (response.statusCode == 200) {
        final rows = parseStandings(utf8.decode(response.bodyBytes));
        if (rows.length >= 6) return rows;
      }
    } catch (_) {
      // Fallback ci-dessous.
    }
    // 2) Fallback : recalcul depuis les matchs terminés (API /teams vide).
    final gamesUri = Uri.parse('$base/games').replace(
      queryParameters: {'season': season},
    );
    final gamesRes = await http
        .get(gamesUri, headers: {
          ..._headers,
          'Referer': 'https://www.nationalleague.ch/',
        })
        .timeout(const Duration(seconds: 25));
    if (gamesRes.statusCode != 200) {
      throw StateError('NL standings HTTP ${gamesRes.statusCode}');
    }
    final rows = standingsFromGamesJson(utf8.decode(gamesRes.bodyBytes));
    if (rows.isEmpty) {
      throw StateError('NL standings: table vide');
    }
    return rows;
  }

  /// Classement NL depuis /api/games (3 pts victoire, 2/1 si OT/SO).
  List<NlStandingRow> standingsFromGamesJson(String body) {
    final decoded = jsonDecode(body);
    if (decoded is! List) throw StateError('NL games: JSON invalide');
    final stats = <String, _NlTeamAcc>{};
    for (final raw in decoded) {
      if (raw is! Map) continue;
      final m = Map<String, dynamic>.from(raw);
      if (m['isExhibition'] == true) continue;
      final base = (m['baseStatus']?.toString() ?? '').toLowerCase();
      final status = (m['status']?.toString() ?? '').toLowerCase();
      final finished = base == 'finished' ||
          status == 'finished' ||
          status == 'end' ||
          status == 'final';
      if (!finished) continue;
      final hr = _int(m['homeTeamResult']);
      final ar = _int(m['awayTeamResult']);
      if (hr == null || ar == null) continue;
      final homeId = m['homeTeamId']?.toString() ?? '';
      final awayId = m['awayTeamId']?.toString() ?? '';
      final homeName = (m['homeTeamName']?.toString() ?? '').trim();
      final awayName = (m['awayTeamName']?.toString() ?? '').trim();
      if (homeName.isEmpty || awayName.isEmpty) continue;
      final home = stats.putIfAbsent(
        homeId.isEmpty ? 'h:$homeName' : homeId,
        () => _NlTeamAcc(
          teamId: homeId,
          name: homeName,
          shortName: (m['homeTeamShortName']?.toString() ?? '').trim(),
        ),
      );
      final away = stats.putIfAbsent(
        awayId.isEmpty ? 'a:$awayName' : awayId,
        () => _NlTeamAcc(
          teamId: awayId,
          name: awayName,
          shortName: (m['awayTeamShortName']?.toString() ?? '').trim(),
        ),
      );
      home.gp++;
      away.gp++;
      home.gf += hr;
      home.ga += ar;
      away.gf += ar;
      away.ga += hr;
      final ot = m['isOvertime'] == true || m['isShootout'] == true;
      if (hr > ar) {
        home.pts += ot ? 2 : 3;
        if (ot) away.pts += 1;
      } else if (ar > hr) {
        away.pts += ot ? 2 : 3;
        if (ot) home.pts += 1;
      }
    }
    final sorted = stats.values.toList()
      ..sort((a, b) {
        final byPts = b.pts.compareTo(a.pts);
        if (byPts != 0) return byPts;
        final byGd = (b.gf - b.ga).compareTo(a.gf - a.ga);
        if (byGd != 0) return byGd;
        return b.gf.compareTo(a.gf);
      });
    return [
      for (var i = 0; i < sorted.length; i++)
        NlStandingRow(
          rank: i + 1,
          teamId: sorted[i].teamId,
          name: sorted[i].name,
          shortName: sorted[i].shortName,
          gamesPlayed: sorted[i].gp,
          points: sorted[i].pts,
          goalDiff: sorted[i].gf - sorted[i].ga,
          isLive: false,
        ),
    ];
  }

  /// Parse brut NL (tous les matchs de la saison).
  List<HockeyMatch> parseNlGames(String body) {
    final decoded = jsonDecode(body);
    if (decoded is! List) throw StateError('NL games: JSON invalide');
    final all = <HockeyMatch>[];
    for (final raw in decoded) {
      if (raw is! Map) continue;
      final m = _nlGameFrom(Map<String, dynamic>.from(raw));
      if (m != null) all.add(m);
    }
    return all;
  }

  /// Matchs Fribourg depuis le feed live CHL (chl.hockey).
  List<HockeyMatch> parseChlGames(String body) {
    final decoded = jsonDecode(body);
    if (decoded is! Map) throw StateError('CHL games: JSON invalide');
    final data = decoded['data'];
    if (data is! List) throw StateError('CHL games: pas de data');
    final all = <HockeyMatch>[];
    for (final raw in data) {
      if (raw is! Map) continue;
      final m = _chlGameFrom(Map<String, dynamic>.from(raw));
      if (m != null) all.add(m);
    }
    return all;
  }

  /// Dernier résultat + live + prochains (NL + CHL fusionnés).
  List<HockeyMatch> pickRecentAndUpcoming(
    List<HockeyMatch> all, {
    DateTime? now,
    int maxUpcoming = 10,
  }) {
    final n = now ?? DateTime.now();
    final sorted = [...all]..sort((a, b) => a.date.compareTo(b.date));
    final recentCutoff = n.subtract(const Duration(hours: 48));
    final live = sorted.where((m) => m.isLive).toList();
    final upcoming = sorted
        .where(
          (m) =>
              !m.isFinished &&
              !m.isLive &&
              !m.date.isBefore(n.subtract(const Duration(hours: 3))),
        )
        .take(maxUpcoming)
        .toList();
    final recent = sorted
        .where((m) => m.isFinished && m.date.isAfter(recentCutoff))
        .toList();
    // Si aucun dans les 48 h, garde le dernier terminé (NL ou CHL).
    final lastFinished = recent.isNotEmpty
        ? recent.last
        : () {
            final finished = sorted.where((m) => m.isFinished).toList();
            return finished.isEmpty ? null : finished.last;
          }();
    final out = <HockeyMatch>[
      if (lastFinished != null) lastFinished,
      ...live,
      ...upcoming,
    ];
    final seen = <String>{};
    final unique = <HockeyMatch>[];
    for (final m in out) {
      final key =
          m.id ?? '${m.date.toIso8601String()}|${m.homeName}|${m.awayName}';
      if (seen.add(key)) unique.add(m);
    }
    unique.sort((a, b) => a.date.compareTo(b.date));
    for (final m in unique) {
      TeamLogoCache.prefetch(m.homeName, m.homeLogoUrl);
      TeamLogoCache.prefetch(m.awayName, m.awayLogoUrl);
    }
    return unique;
  }

  /// Conservé pour tests / anciens appels : NL seul, puis pick.
  List<HockeyMatch> parseGames(String body, {DateTime? now, int maxUpcoming = 10}) {
    return pickRecentAndUpcoming(
      parseNlGames(body),
      now: now,
      maxUpcoming: maxUpcoming,
    );
  }

  List<NlStandingRow> parseStandings(String body) {
    final decoded = jsonDecode(body);
    if (decoded is! List) throw StateError('NL standings: JSON invalide');
    final rows = <NlStandingRow>[];
    for (final raw in decoded) {
      if (raw is! Map) continue;
      final m = Map<String, dynamic>.from(raw);
      final rank = _int(m['rank']);
      final name = (m['name']?.toString() ?? '').trim();
      if (rank == null || name.isEmpty) continue;
      rows.add(
        NlStandingRow(
          rank: rank,
          teamId: m['teamId']?.toString() ?? '',
          name: name,
          shortName: (m['shortName']?.toString() ?? '').trim(),
          gamesPlayed: _int(m['gp']) ?? 0,
          points: _int(m['po']) ?? 0,
          goalDiff: _int(m['go']) ?? 0,
          isLive: m['isLive'] == true,
        ),
      );
    }
    rows.sort((a, b) => a.rank.compareTo(b.rank));
    return rows;
  }

  static HockeyMatch? _nlGameFrom(Map<String, dynamic> m) {
    final dateRaw = m['date']?.toString() ?? '';
    final parsed = DateTime.tryParse(dateRaw);
    if (parsed == null) return null;
    final home = (m['homeTeamName']?.toString() ?? '').trim();
    final away = (m['awayTeamName']?.toString() ?? '').trim();
    if (home.isEmpty || away.isEmpty) return null;
    final homeShort = (m['homeTeamShortName']?.toString() ?? '').trim();
    final awayShort = (m['awayTeamShortName']?.toString() ?? '').trim();
    return HockeyMatch(
      id: m['gameId']?.toString(),
      date: parsed.toLocal(),
      homeName: home,
      awayName: away,
      homeShort: homeShort,
      awayShort: awayShort,
      status: (m['status']?.toString() ?? 'beforeStartOfPlay').trim(),
      homeScore: _int(m['homeTeamResult']),
      awayScore: _int(m['awayTeamResult']),
      isOvertime: m['isOvertime'] == true,
      isShootout: m['isShootout'] == true,
      isExhibition: m['isExhibition'] == true,
      arena: (m['arena']?.toString() ?? '').trim(),
      homeLogoUrl: logoUrlFor(name: home, shortName: homeShort),
      awayLogoUrl: logoUrlFor(name: away, shortName: awayShort),
      competition: 'NL',
    );
  }

  static HockeyMatch? _chlGameFrom(Map<String, dynamic> m) {
    final teams = m['teams'];
    if (teams is! Map) return null;
    final homeT = teams['home'];
    final awayT = teams['away'];
    if (homeT is! Map || awayT is! Map) return null;
    final homeExt = homeT['externalId']?.toString() ?? '';
    final awayExt = awayT['externalId']?.toString() ?? '';
    final friId = HockeyMatch.chlExternalId;
    if (homeExt != friId && awayExt != friId) return null;

    final dateRaw = m['startDate']?.toString() ?? '';
    final parsed = DateTime.tryParse(dateRaw);
    if (parsed == null) return null;

    final home = (homeT['name']?.toString() ?? '').trim();
    final away = (awayT['name']?.toString() ?? '').trim();
    if (home.isEmpty || away.isEmpty) return null;
    final homeShort = (homeT['shortName']?.toString() ?? '').trim();
    final awayShort = (awayT['shortName']?.toString() ?? '').trim();

    final results = m['results'];
    int? homeScore;
    int? awayScore;
    if (results is Map) {
      final scores = results['scores'];
      if (scores is Map) {
        homeScore = _int(scores['home']);
        awayScore = _int(scores['away']);
      }
    }

    final rawStatus = (m['status']?.toString() ?? 'not-started').trim();
    final stateName =
        ((m['state'] is Map) ? (m['state'] as Map)['name']?.toString() : null) ??
            '';
    final status = _normalizeChlStatus(rawStatus, stateName);

    final venue = m['venue'];
    final arena =
        venue is Map ? (venue['name']?.toString() ?? '').trim() : '';

    final stage = m['stage'];
    var competition = 'CHL';
    if (stage is Map) {
      final group = stage['group'];
      final round = stage['round'];
      final gName = group is Map ? (group['name']?.toString() ?? '').trim() : '';
      final rName = round is Map ? (round['name']?.toString() ?? '').trim() : '';
      if (gName.isNotEmpty) {
        competition = rName.isNotEmpty ? 'CHL · $gName' : 'CHL · $gName';
      }
    }

    final entityId = m['_entityId']?.toString();
    final externalId = m['externalId']?.toString();

    return HockeyMatch(
      id: entityId ?? (externalId != null ? 'chl-$externalId' : null),
      date: parsed.toLocal(),
      homeName: home,
      awayName: away,
      homeShort: homeShort,
      awayShort: awayShort,
      status: status,
      homeScore: homeScore,
      awayScore: awayScore,
      arena: arena,
      homeLogoUrl: logoUrlFor(name: home, shortName: homeShort),
      awayLogoUrl: logoUrlFor(name: away, shortName: awayShort),
      competition: competition,
    );
  }

  static String _normalizeChlStatus(String status, String stateName) {
    final s = status.toLowerCase().trim();
    final st = stateName.toLowerCase().trim();
    if (s == 'finished' ||
        s.contains('final') ||
        st.contains('fulltime') ||
        st.contains('full time') ||
        st == 'f') {
      return 'finished';
    }
    if (s == 'not-started' ||
        s == 'notstarted' ||
        s == 'scheduled' ||
        s == 'fixture') {
      return 'beforeStartOfPlay';
    }
    if (s.contains('live') ||
        s.contains('progress') ||
        st.contains('period') ||
        st.contains('intermission') ||
        st.contains('live')) {
      return 'live';
    }
    // Statut CHL inconnu : garder brut (isLive gère le reste).
    return status;
  }

  static int? _int(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse('$v');
  }
}

class _NlTeamAcc {
  _NlTeamAcc({
    required this.teamId,
    required this.name,
    required this.shortName,
  });

  final String teamId;
  final String name;
  final String shortName;
  int gp = 0;
  int pts = 0;
  int gf = 0;
  int ga = 0;
}
