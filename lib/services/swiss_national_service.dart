import 'dart:convert';

import 'package:http/http.dart' as http;

/// Match Nati (foot) ou équipe de Suisse (hockey) en direct — source ESPN.
class SwissNationalLiveMatch {
  const SwissNationalLiveMatch({
    required this.sport,
    required this.competition,
    required this.homeName,
    required this.awayName,
    required this.homeShort,
    required this.awayShort,
    required this.homeLogoUrl,
    required this.awayLogoUrl,
    required this.homeScore,
    required this.awayScore,
    required this.clockLabel,
    required this.detailLabel,
  });

  /// `football` | `hockey`
  final String sport;
  final String competition;
  final String homeName;
  final String awayName;
  final String homeShort;
  final String awayShort;
  final String homeLogoUrl;
  final String awayLogoUrl;
  final int homeScore;
  final int awayScore;
  /// Ex. `67'` ou `P2 · 08:12`
  final String clockLabel;
  final String detailLabel;

  bool get isFootball => sport == 'football';
  String get scoreLabel => '$homeScore – $awayScore';

  /// Démo portail : Nati foot en direct.
  factory SwissNationalLiveMatch.demoFootball() {
    return const SwissNationalLiveMatch(
      sport: 'football',
      competition: 'Nations League',
      homeName: 'Switzerland',
      awayName: 'France',
      homeShort: 'SUI',
      awayShort: 'FRA',
      homeLogoUrl:
          'https://a.espncdn.com/i/teamlogos/countries/500/sui.png',
      awayLogoUrl:
          'https://a.espncdn.com/i/teamlogos/countries/500/fra.png',
      homeScore: 1,
      awayScore: 0,
      clockLabel: "67'",
      detailLabel: "67'",
    );
  }

  /// Démo portail : Suisse hockey en direct.
  factory SwissNationalLiveMatch.demoHockey() {
    return const SwissNationalLiveMatch(
      sport: 'hockey',
      competition: 'IIHF',
      homeName: 'Switzerland',
      awayName: 'Canada',
      homeShort: 'SUI',
      awayShort: 'CAN',
      homeLogoUrl:
          'https://a.espncdn.com/i/teamlogos/countries/500/sui.png',
      awayLogoUrl:
          'https://a.espncdn.com/i/teamlogos/countries/500/can.png',
      homeScore: 2,
      awayScore: 1,
      clockLabel: 'P2 · 08:12',
      detailLabel: '2nd Period',
    );
  }
}

class SwissNationalService {
  static const _ua = {
    'User-Agent': 'SalonKiosk/1.0 (salon mural)',
    'Accept': 'application/json',
  };

  static const _soccerPaths = [
    'soccer/uefa.nations',
    'soccer/fifa.world',
    'soccer/uefa.euroq',
    'soccer/fifa.worldq.uefa',
    'soccer/fifa.friendly',
    'soccer/uefa.euro',
  ];

  static const _hockeyPaths = [
    'hockey/nhl', // rarement utile, mais parfois tournois
  ];

  Future<SwissNationalLiveMatch?> fetchLive() async {
    for (final path in _soccerPaths) {
      final m = await _fromScoreboard(path, sport: 'football');
      if (m != null) return m;
    }
    for (final path in _hockeyPaths) {
      final m = await _fromScoreboard(path, sport: 'hockey');
      if (m != null) return m;
    }
    // Scoreboard du jour (tous soccer) — filet.
    final today = DateTime.now();
    final yyyymmdd =
        '${today.year}${today.month.toString().padLeft(2, '0')}${today.day.toString().padLeft(2, '0')}';
    return _fromScoreboard(
      'soccer/scoreboard',
      sport: 'football',
      query: {'dates': yyyymmdd},
      baseOverride:
          'https://site.api.espn.com/apis/site/v2/sports/soccer/scoreboard',
    );
  }

  Future<SwissNationalLiveMatch?> _fromScoreboard(
    String path, {
    required String sport,
    Map<String, String>? query,
    String? baseOverride,
  }) async {
    final uri = Uri.parse(
      baseOverride ??
          'https://site.api.espn.com/apis/site/v2/sports/$path/scoreboard',
    ).replace(queryParameters: query);
    try {
      final res = await http
          .get(uri, headers: _ua)
          .timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) return null;
      return _parseScoreboard(utf8.decode(res.bodyBytes), sport: sport);
    } catch (_) {
      return null;
    }
  }

  SwissNationalLiveMatch? _parseScoreboard(
    String body, {
    required String sport,
  }) {
    final decoded = jsonDecode(body);
    if (decoded is! Map) return null;
    final events = decoded['events'];
    if (events is! List) return null;
    for (final raw in events) {
      if (raw is! Map) continue;
      final ev = Map<String, dynamic>.from(raw);
      final status = ev['status'];
      final type = status is Map ? status['type'] : null;
      final state = type is Map ? '${type['state'] ?? ''}'.toLowerCase() : '';
      final completed = type is Map && type['completed'] == true;
      if (completed || state == 'pre' || state == 'post') continue;
      final competitions = ev['competitions'];
      if (competitions is! List || competitions.isEmpty) continue;
      final comp0 = competitions.first;
      if (comp0 is! Map) continue;
      final competitors = comp0['competitors'];
      if (competitors is! List || competitors.length < 2) continue;

      Map<String, dynamic>? home;
      Map<String, dynamic>? away;
      for (final c in competitors) {
        if (c is! Map) continue;
        final m = Map<String, dynamic>.from(c);
        final ha = '${m['homeAway'] ?? ''}'.toLowerCase();
        if (ha == 'home') home = m;
        if (ha == 'away') away = m;
      }
      home ??= Map<String, dynamic>.from(competitors[0] as Map);
      away ??= Map<String, dynamic>.from(competitors[1] as Map);

      final homeTeam = home['team'];
      final awayTeam = away['team'];
      if (homeTeam is! Map || awayTeam is! Map) continue;
      final homeName = '${homeTeam['displayName'] ?? homeTeam['name'] ?? ''}'.trim();
      final awayName = '${awayTeam['displayName'] ?? awayTeam['name'] ?? ''}'.trim();
      if (!_involvesSwitzerland(homeName, awayName, homeTeam, awayTeam)) {
        continue;
      }

      final homeScore = int.tryParse('${home['score'] ?? 0}') ?? 0;
      final awayScore = int.tryParse('${away['score'] ?? 0}') ?? 0;
      final detail = type is Map
          ? '${type['detail'] ?? type['shortDetail'] ?? ''}'.trim()
          : '';
      final clock = status is Map
          ? '${status['displayClock'] ?? ''}'.trim()
          : '';
      final period = status is Map ? status['period'] : null;
      String clockLabel;
      if (sport == 'hockey') {
        final p = period is num ? 'P${period.toInt()}' : '';
        clockLabel = [
          if (p.isNotEmpty) p,
          if (clock.isNotEmpty) clock,
        ].join(' · ');
        if (clockLabel.isEmpty) clockLabel = detail;
      } else {
        clockLabel = clock.isNotEmpty
            ? (clock.endsWith("'") ? clock : "$clock'")
            : detail;
      }

      final league = ev['league'];
      final competition = league is Map
          ? '${league['name'] ?? league['abbreviation'] ?? 'International'}'
          : (sport == 'hockey' ? 'Suisse' : 'Nati');

      return SwissNationalLiveMatch(
        sport: sport,
        competition: competition,
        homeName: homeName,
        awayName: awayName,
        homeShort: '${homeTeam['abbreviation'] ?? homeName}'.trim(),
        awayShort: '${awayTeam['abbreviation'] ?? awayName}'.trim(),
        homeLogoUrl: '${homeTeam['logo'] ?? ''}'.trim(),
        awayLogoUrl: '${awayTeam['logo'] ?? ''}'.trim(),
        homeScore: homeScore,
        awayScore: awayScore,
        clockLabel: clockLabel,
        detailLabel: detail,
      );
    }
    return null;
  }

  static bool _involvesSwitzerland(
    String homeName,
    String awayName,
    Map homeTeam,
    Map awayTeam,
  ) {
    bool hit(String n, Map t) {
      final lower = n.toLowerCase();
      final abbr = '${t['abbreviation'] ?? ''}'.toUpperCase();
      final country = '${t['location'] ?? ''}'.toLowerCase();
      return lower.contains('switzerland') ||
          lower.contains('suisse') ||
          lower.contains('schweiz') ||
          lower == 'swiss' ||
          abbr == 'SUI' ||
          abbr == 'SUIZ' ||
          country.contains('switzerland');
    }

    return hit(homeName, homeTeam) || hit(awayName, awayTeam);
  }
}
