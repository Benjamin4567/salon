import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models.dart';

/// Chrono officiel ESPN pour les clubs (Super League / etc.).
class EspnClubClockService {
  static const _ua = {
    'User-Agent': 'SalonKiosk/1.0',
    'Accept': 'application/json',
  };

  /// Enrichit un match LS avec le `displayClock` ESPN (sui.1) si trouvé.
  Future<LsMatch> enrichLs(LsMatch match) async {
    if (!match.isLive && !match.isToday) return match;
    final clock = await _soccerClockFor(
      home: match.homeTeam,
      away: match.awayTeam,
      wantLausanne: true,
    );
    if (clock == null || clock.isEmpty) return match;
    return match.copyWith(officialClock: clock);
  }

  Future<String?> _soccerClockFor({
    required String home,
    required String away,
    bool wantLausanne = false,
  }) async {
    final today = DateTime.now();
    final yyyymmdd =
        '${today.year}${today.month.toString().padLeft(2, '0')}${today.day.toString().padLeft(2, '0')}';
    final uri = Uri.parse(
      'https://site.api.espn.com/apis/site/v2/sports/soccer/sui.1/scoreboard',
    ).replace(queryParameters: {'dates': yyyymmdd});
    try {
      final res = await http
          .get(uri, headers: _ua)
          .timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return null;
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      if (decoded is! Map) return null;
      final events = decoded['events'];
      if (events is! List) return null;
      for (final raw in events) {
        if (raw is! Map) continue;
        final ev = Map<String, dynamic>.from(raw);
        final status = ev['status'];
        final type = status is Map ? status['type'] : null;
        final state =
            type is Map ? '${type['state'] ?? ''}'.toLowerCase() : '';
        if (state != 'in') continue;

        final competitions = ev['competitions'];
        if (competitions is! List || competitions.isEmpty) continue;
        final comp0 = competitions.first;
        if (comp0 is! Map) continue;
        final competitors = comp0['competitors'];
        if (competitors is! List || competitors.length < 2) continue;

        String homeName = '';
        String awayName = '';
        for (final c in competitors) {
          if (c is! Map) continue;
          final m = Map<String, dynamic>.from(c);
          final team = m['team'];
          if (team is! Map) continue;
          final name =
              '${team['displayName'] ?? team['name'] ?? ''}'.trim();
          final ha = '${m['homeAway'] ?? ''}'.toLowerCase();
          if (ha == 'home') homeName = name;
          if (ha == 'away') awayName = name;
        }
        if (homeName.isEmpty || awayName.isEmpty) continue;

        final involvesLs = _isLausanne(homeName) || _isLausanne(awayName);
        if (wantLausanne && !involvesLs) continue;
        if (!_teamsMatch(home, away, homeName, awayName) && !involvesLs) {
          continue;
        }

        final clock = status is Map
            ? '${status['displayClock'] ?? ''}'.trim()
            : '';
        final detail = type is Map
            ? '${type['detail'] ?? type['shortDetail'] ?? ''}'.trim()
            : '';
        if (clock.isNotEmpty) {
          return clock.endsWith("'") ? clock : "$clock'";
        }
        if (detail.isNotEmpty) return detail;
      }
    } catch (_) {}
    return null;
  }

  static bool _isLausanne(String name) {
    final n = name.toLowerCase();
    return n.contains('lausanne');
  }

  static bool _teamsMatch(
    String aHome,
    String aAway,
    String bHome,
    String bAway,
  ) {
    bool hit(String a, String b) {
      final x = a.toLowerCase();
      final y = b.toLowerCase();
      return x.contains(y) || y.contains(x);
    }

    return (hit(aHome, bHome) && hit(aAway, bAway)) ||
        (hit(aHome, bAway) && hit(aAway, bHome));
  }
}
