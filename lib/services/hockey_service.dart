import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models.dart';
import 'team_logo_cache.dart';

/// Matchs du HC Fribourg-Gottéron (National League + CHL)
/// + classement National League.
///
/// Source principale historique : `nationalleague.ch/api` (souvent vide
/// depuis fin 2026). Secours : HTML SIHF Game Center.
class HockeyService {
  static const base = 'https://www.nationalleague.ch/api';
  static const sihfBase = 'https://www.sihf.ch';
  static const chlLiveEvents =
      'https://www.chl.hockey/api/s3/live?q=live-events.json';
  static const teamId = HockeyMatch.frTeamId;
  static const _logoCdn =
      'https://swisshockeynews.ch/images/IMAGES/Club-Logos/Icons/teamhubs';

  static const _headers = {
    'User-Agent': 'SalonKiosk/1.0',
    'Accept': 'application/json',
  };

  static const _htmlHeaders = {
    'User-Agent': 'SalonKiosk/1.0 (salon mural)',
    'Accept': 'text/html,application/xhtml+xml,*/*',
    'Referer': 'https://www.sihf.ch/',
  };

  static String sihfLogoUrl(String teamId) {
    final id = teamId.trim();
    if (id.isEmpty) return '';
    return '$sihfBase/images/team/$id.png';
  }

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
    List<HockeyMatch> nl = const [];
    try {
      nl = await nlFuture;
    } catch (_) {
      nl = const [];
    }
    if (nl.isEmpty) {
      try {
        nl = await _fetchSihfGames();
      } catch (_) {
        nl = const [];
      }
    }
    List<HockeyMatch> chl = const [];
    try {
      chl = await chlFuture;
    } catch (_) {
      // CHL optionnel — on garde au moins la NL.
    }
    final merged = pickRecentAndUpcoming([...nl, ...chl]);
    if (merged.isEmpty && nl.isEmpty && chl.isEmpty) {
      throw StateError('Hockey: aucun match NL/CHL');
    }
    return _enrichLiveClocks(merged);
  }

  /// Complète période / chrono via l’overview NL (gameTime officiel).
  Future<List<HockeyMatch>> _enrichLiveClocks(List<HockeyMatch> games) async {
    final out = <HockeyMatch>[];
    for (final g in games) {
      if (!g.isLive || g.id == null || g.id!.trim().isEmpty || g.isChl) {
        out.add(g);
        continue;
      }
      try {
        out.add(await _enrichFromNlOverview(g));
      } catch (_) {
        out.add(g);
      }
    }
    return out;
  }

  Future<HockeyMatch> _enrichFromNlOverview(HockeyMatch g) async {
    final uri = Uri.parse('$base/games/${g.id}');
    final res =
        await http.get(uri, headers: _headers).timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) return g;
    final decoded = jsonDecode(utf8.decode(res.bodyBytes));
    if (decoded is! Map) return g;
    final overview = decoded['overview'];
    if (overview is! Map) return g;
    final ov = Map<String, dynamic>.from(overview);
    final status = (ov['status']?.toString() ?? g.status).trim();
    final gameTime = _int(ov['gameTime']);
    final period = _periodFromStatusText(status).isNotEmpty
        ? _periodFromStatusText(status)
        : _periodFromGameTime(gameTime, ot: ov['isOvertime'] == true);
    // Chrono = décompte local depuis cette synchro (tic-tac chaque seconde).
    return g.copyWith(
      status: status.isNotEmpty ? status : g.status,
      homeScore: _int(ov['homeTeamResult']) ?? g.homeScore,
      awayScore: _int(ov['awayTeamResult']) ?? g.awayScore,
      isOvertime: ov['isOvertime'] == true,
      isShootout: ov['isShootout'] == true,
      officialPeriod: period,
      officialClock: '',
      gameTimeMinutes: gameTime ?? 0,
    );
  }

  /// Ticker réel (buts / pénalités) depuis `/games/{id}`.
  Future<List<HockeyTickerEvent>> fetchGameTicker(String gameId) async {
    final id = gameId.trim();
    if (id.isEmpty) return const [];
    final uri = Uri.parse('$base/games/$id');
    final res =
        await http.get(uri, headers: _headers).timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) return const [];
    final decoded = jsonDecode(utf8.decode(res.bodyBytes));
    if (decoded is! Map) return const [];
    return parseGameTicker(Map<String, dynamic>.from(decoded));
  }

  static List<HockeyTickerEvent> parseGameTicker(Map<String, dynamic> decoded) {
    final out = <HockeyTickerEvent>[];
    final periods = decoded['actions'];
    if (periods is List) {
      for (final p in periods) {
        if (p is! Map) continue;
        final raw = p['actions'];
        if (raw is! List) continue;
        for (final e in raw) {
          if (e is! Map) continue;
          final kind = (e['action']?.toString() ?? '').trim().toLowerCase();
          if (kind != 'goal' && kind != 'foul' && kind != 'out') continue;
          final first = (e['playerFirstName']?.toString() ?? '').trim();
          final last = (e['playerLastName']?.toString() ?? '').trim();
          final name = '$first $last'.trim();
          final a1 = (e['assist1LastName']?.toString() ?? '').trim();
          final time = int.tryParse('${e['time'] ?? ''}') ?? 0;
          out.add(
            HockeyTickerEvent(
              kind: kind,
              timeSec: time,
              playerName: name.isEmpty ? '—' : name,
              isHome: e['homeTeam'] == true,
              period: _int(e['third']) ?? 0,
              foulMinutes: _int(e['foulMinutes']) ?? 0,
              assistName: a1,
              homeScore: _int(e['homeTeamResult']),
              awayScore: _int(e['awayTeamResult']),
            ),
          );
        }
      }
    }
    out.sort((a, b) => a.timeSec.compareTo(b.timeSec));
    return out;
  }

  static String _periodFromGameTime(int? gt, {bool ot = false}) {
    if (gt == null) return '';
    if (ot || gt > 60) return 'PR';
    if (gt >= 60) return 'P3';
    if (gt == 20 || gt == 40) return 'Pause';
    if (gt < 20) return 'P1'; // inclut 0 = début P1
    if (gt < 40) return 'P2';
    return 'P3';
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

  Future<List<HockeyMatch>> _fetchSihfGames() async {
    final uri = Uri.parse('$sihfBase/umbraco/GameCenter/Team/GetGames')
        .replace(queryParameters: {
      'teamId': teamId,
      'leagueId': '1',
      'regionId': '1',
    });
    final response = await http
        .get(uri, headers: _htmlHeaders)
        .timeout(const Duration(seconds: 25));
    if (response.statusCode != 200) {
      throw StateError('SIHF games HTTP ${response.statusCode}');
    }
    final games = parseSihfGamesHtml(utf8.decode(response.bodyBytes));
    if (games.isEmpty) {
      throw StateError('SIHF games: vide');
    }
    return games;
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
    // 2) Recalcul depuis /api/games (souvent aussi vide).
    try {
      final gamesUri = Uri.parse('$base/games').replace(
        queryParameters: {'season': season},
      );
      final gamesRes = await http
          .get(gamesUri, headers: {
            ..._headers,
            'Referer': 'https://www.nationalleague.ch/',
          })
          .timeout(const Duration(seconds: 25));
      if (gamesRes.statusCode == 200) {
        final rows = standingsFromGamesJson(utf8.decode(gamesRes.bodyBytes));
        if (rows.length >= 6) return rows;
      }
    } catch (_) {
      // Fallback SIHF.
    }
    // 3) SIHF Game Center (HTML) — source fiable quand l’API NL est vide.
    final sihfUri = Uri.parse('$sihfBase/umbraco/GameCenter/League/GetStandings')
        .replace(queryParameters: {
      'leagueId': '1',
      'regionId': '1',
    });
    final sihfRes = await http
        .get(sihfUri, headers: _htmlHeaders)
        .timeout(const Duration(seconds: 25));
    if (sihfRes.statusCode != 200) {
      throw StateError('NL standings HTTP ${sihfRes.statusCode}');
    }
    final rows = parseSihfStandingsHtml(utf8.decode(sihfRes.bodyBytes));
    if (rows.isEmpty) {
      throw StateError('NL standings: table vide');
    }
    return rows;
  }

  /// Classement NL depuis le HTML SIHF Game Center.
  List<NlStandingRow> parseSihfStandingsHtml(String body) {
    final rows = <NlStandingRow>[];
    final trRe = RegExp(r'<tr[^>]*>([\s\S]*?)</tr>', caseSensitive: false);
    for (final m in trRe.allMatches(body)) {
      final tr = m.group(1) ?? '';
      if (!tr.contains('c-gc-table__team')) continue;
      final cells = RegExp(r'<td[^>]*>([\s\S]*?)</td>', caseSensitive: false)
          .allMatches(tr)
          .map((c) => c.group(1) ?? '')
          .toList();
      if (cells.length < 4) continue;
      final rank = _int(_stripHtml(cells[0]));
      final name = _htmlUnescape(
        RegExp(
          r'c-gc-table__name--desktop[^>]*>([^<]+)',
          caseSensitive: false,
        ).firstMatch(cells[1])?.group(1)?.trim() ??
            '',
      );
      final shortName = _htmlUnescape(
        RegExp(
          r'c-gc-table__name--mobile[^>]*>([^<]+)',
          caseSensitive: false,
        ).firstMatch(cells[1])?.group(1)?.trim() ??
            '',
      );
      final teamIdMatch = RegExp(r'team/1-1-(\d+)').firstMatch(cells[1]);
      final tid = teamIdMatch?.group(1) ?? '';
      final gp = _int(_stripHtml(cells[2])) ?? 0;
      final pts = _int(_stripHtml(cells[3])) ?? 0;
      // Dernières colonnes usuelles : GF, GA, GD
      int goalDiff = 0;
      if (cells.length >= 14) {
        goalDiff = _int(_stripHtml(cells[13])) ?? 0;
      } else if (cells.length >= 3) {
        final gf = _int(_stripHtml(cells[cells.length - 3]));
        final ga = _int(_stripHtml(cells[cells.length - 2]));
        if (gf != null && ga != null) goalDiff = gf - ga;
      }
      if (rank == null || name.isEmpty) continue;
      rows.add(
        NlStandingRow(
          rank: rank,
          teamId: tid,
          name: name,
          shortName: shortName,
          gamesPlayed: gp,
          points: pts,
          goalDiff: goalDiff,
          isLive: false,
        ),
      );
    }
    rows.sort((a, b) => a.rank.compareTo(b.rank));
    return rows;
  }

  /// Matchs Fribourg depuis le HTML SIHF Game Center.
  List<HockeyMatch> parseSihfGamesHtml(String body) {
    final days = body.split('c-team-schedule__day');
    final all = <HockeyMatch>[];
    for (final day in days.skip(1)) {
      final dateRaw =
          RegExp(r'data-date="(\d{4}-\d{2}-\d{2})"').firstMatch(day)?.group(1);
      if (dateRaw == null) continue;
      final dayDate = DateTime.tryParse(dateRaw);
      if (dayDate == null) continue;

      for (final gm in RegExp(
        r'<a\s[^>]*class="[^"]*c-game-preview[^"]*"[\s\S]*?</a>',
        caseSensitive: false,
      ).allMatches(day)) {
        final chunk = gm.group(0) ?? '';
        final parsed = _sihfGameFromChunk(chunk, dayDate);
        if (parsed != null) all.add(parsed);
      }
    }
    return all;
  }

  HockeyMatch? _sihfGameFromChunk(String chunk, DateTime dayDate) {
    final homeId =
        RegExp(r'data-home-team-id="(\d+)"').firstMatch(chunk)?.group(1) ?? '';
    final awayId =
        RegExp(r'data-away-team-id="(\d+)"').firstMatch(chunk)?.group(1) ?? '';
    final gameId =
        RegExp(r'data-game-id="(\d+)"').firstMatch(chunk)?.group(1);
    final live = chunk.contains('data-is-live="true"');

    final alts = RegExp(r'alt="([^"]+)"')
        .allMatches(chunk)
        .map((m) => _htmlUnescape(m.group(1) ?? '').trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (alts.length < 2) return null;
    final home = alts[0];
    final away = alts[1];

    final leagueShort = _stripHtml(
      RegExp(
        r'c-game-preview__league-name--short[^>]*>([\s\S]*?)</span>',
        caseSensitive: false,
      ).firstMatch(chunk)?.group(1) ??
          'NL',
    );
    final phase = _stripHtml(
      RegExp(
        r'c-game-preview__phase-name[^>]*>([\s\S]*?)</span>',
        caseSensitive: false,
      ).firstMatch(chunk)?.group(1) ??
          '',
    ).toLowerCase();
    final timeRaw = _stripHtml(
      RegExp(
        r'c-game-preview__time[^>]*>([\s\S]*?)</div>',
        caseSensitive: false,
      ).firstMatch(chunk)?.group(1) ??
          '',
    );
    final statusRaw = _stripHtml(
      RegExp(
        r'c-game-preview__status[^>]*>([\s\S]*?)</div>',
        caseSensitive: false,
      ).firstMatch(chunk)?.group(1) ??
          '',
    );

    final scoreMatches = RegExp(
      r'c-game-preview__team-score[^>]*>\s*(\d+)',
      caseSensitive: false,
    )
        .allMatches(chunk)
        .map((m) => _int(m.group(1)))
        .whereType<int>()
        .toList();
    int? homeScore;
    int? awayScore;
    if (scoreMatches.length >= 2) {
      homeScore = scoreMatches[0];
      awayScore = scoreMatches[1];
    }

    final finished = timeRaw.toLowerCase().contains('ende') ||
        statusRaw.toLowerCase().contains('ende') ||
        statusRaw.toLowerCase().contains('beendet') ||
        statusRaw.toLowerCase().contains('terminé') ||
        statusRaw.toLowerCase().contains('termine');
    final ot = statusRaw.toLowerCase().contains('ot') ||
        statusRaw.toLowerCase().contains('verläng') ||
        chunk.toLowerCase().contains('nach ot');
    final so = statusRaw.toLowerCase().contains('so') ||
        statusRaw.toLowerCase().contains('penalt') ||
        chunk.toLowerCase().contains('nach so');

    String status;
    if (live) {
      // Garde le texte SIHF (période / pause) — plus fiable que « live » nu.
      final raw = statusRaw.trim();
      status = raw.isNotEmpty ? raw : 'live';
    } else if (finished || (homeScore != null && awayScore != null)) {
      status = 'finished';
    } else {
      status = 'beforeStartOfPlay';
    }
    final periodFromStatus = _periodFromStatusText(statusRaw);

    var hour = 0;
    var minute = 0;
    final hm = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(timeRaw);
    if (hm != null) {
      hour = int.tryParse(hm.group(1)!) ?? 0;
      minute = int.tryParse(hm.group(2)!) ?? 0;
    }
    final date = DateTime(dayDate.year, dayDate.month, dayDate.day, hour, minute);

    final homeLogo = homeId.isNotEmpty
        ? sihfLogoUrl(homeId)
        : logoUrlFor(name: home);
    final awayLogo = awayId.isNotEmpty
        ? sihfLogoUrl(awayId)
        : logoUrlFor(name: away);

    final competition = leagueShort.isEmpty ? 'NL' : leagueShort;
    final exhibition = phase.contains('exhibition') ||
        phase.contains('vorbereit') ||
        phase.contains('freundschaft');

    return HockeyMatch(
      id: gameId,
      date: date,
      homeName: home,
      awayName: away,
      homeShort: _shortFromName(home),
      awayShort: _shortFromName(away),
      status: status,
      homeScore: homeScore,
      awayScore: awayScore,
      isOvertime: ot,
      isShootout: so,
      isExhibition: exhibition,
      homeLogoUrl: homeLogo,
      awayLogoUrl: awayLogo,
      competition: competition,
      officialPeriod: periodFromStatus,
    );
  }

  static String _periodFromStatusText(String raw) {
    final s = raw.toLowerCase().trim();
    if (s.isEmpty) return '';
    // Statuts NL app : firstThirdRunning, secondThirdEnded, …
    if (s.contains('firstthird')) {
      return s.contains('end') ? 'Pause' : 'P1';
    }
    if (s.contains('secondthird')) {
      return s.contains('end') ? 'Pause' : 'P2';
    }
    if (s.contains('thirdthird') ||
        (s.contains('third') && s.contains('running') && !s.contains('first') && !s.contains('second'))) {
      return s.contains('end') ? 'Pause' : 'P3';
    }
    final m = RegExp(r'(?:period|période|drittel|p)\s*([1-3])').firstMatch(s);
    if (m != null) return 'P${m.group(1)}';
    if (RegExp(r'\b([1-3])\.\s*drittel\b').hasMatch(s)) {
      final d = RegExp(r'\b([1-3])\.\s*drittel\b').firstMatch(s);
      return 'P${d!.group(1)}';
    }
    if (s.contains('intermission') ||
        s.contains('pause') ||
        s.contains('drittelpause') ||
        s.contains('break')) {
      return 'Pause';
    }
    if (s.contains('overtime') || s.contains('verläng') || s == 'ot') {
      return 'PR';
    }
    if (s.contains('shootout') || s.contains('penalt') || s == 'so') {
      return 'TAB';
    }
    return '';
  }

  static String _shortFromName(String name) {
    final n = name.toLowerCase();
    if (n.contains('gott') || n.contains('fribourg')) return 'FRI';
    if (n.contains('zug')) return 'EVZ';
    if (n.contains('lugano')) return 'HCL';
    if (n.contains('davos')) return 'HCD';
    if (n.contains('bern')) return 'SCB';
    if (n.contains('servette') || n.contains('genève') || n.contains('geneve')) {
      return 'GSHC';
    }
    if (n.contains('ambr')) return 'HCA';
    if (n.contains('biel')) return 'EHCB';
    if (n.contains('lausanne')) return 'LHC';
    if (n.contains('ajoie')) return 'AJO';
    if (n.contains('kloten')) return 'EHCK';
    if (n.contains('tiger') || n.contains('langnau')) return 'SCL';
    if (n.contains('rapperswil') || n.contains('lakers')) return 'SCRJ';
    if (n.contains('lion') || n.contains('zsc') || n.contains('zürich')) {
      return 'ZSC';
    }
    final parts = name.split(RegExp(r'\s+'));
    if (parts.isEmpty) return name;
    return parts.map((p) => p.isEmpty ? '' : p[0]).join().toUpperCase();
  }

  static String _stripHtml(String raw) {
    return _htmlUnescape(
      raw
          .replaceAll(RegExp(r'<[^>]+>'), ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim(),
    );
  }

  static String _htmlUnescape(String raw) {
    return raw
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&#xE9;', 'é')
        .replaceAll('&#233;', 'é')
        .replaceAll('&eacute;', 'é')
        .replaceAll('&#xE8;', 'è')
        .replaceAll('&#232;', 'è')
        .replaceAll('&egrave;', 'è')
        .replaceAll('&#xFC;', 'ü')
        .replaceAll('&#252;', 'ü')
        .trim();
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
