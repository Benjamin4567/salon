import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../models.dart';
import 'team_logo_cache.dart';

/// Prochains matchs LS + scores via l’API officielle Aico (CDN).
class LsMatchService {
  static const apiBase =
      'https://lausanne-data.b-cdn.net/api/v1/match-center/soccer-matches';
  static const clubId = '1'; // équipe masculine
  static const pageSize = 20;

  Future<List<LsMatch>> fetch() async {
    return _fetchPage(upcomingOnly: true);
  }

  /// Match du jour (à venir, en cours ou terminé) avec score si dispo.
  Future<LsMatch?> fetchTodayMatch() async {
    final today = DateTime.now();
    final day = DateTime(today.year, today.month, today.day);

    // Calendrier saison complet (passés + à venir) — scores inclus.
    final season = await _fetchPage(upcomingOnly: false, size: 40);
    for (final m in season) {
      if (_sameDay(m.date, day)) return m;
    }

    // Fallback upcoming seul.
    final upcoming = await _fetchPage(upcomingOnly: true);
    for (final m in upcoming) {
      if (_sameDay(m.date, day)) return m;
    }
    return null;
  }

  Future<List<LsMatch>> _fetchPage({
    required bool upcomingOnly,
    bool sortDesc = false,
    int size = pageSize,
  }) async {
    final season = currentSeason();
    final params = <String, String>{
      'filter[soccerClubId]': clubId,
      'filter[leagueWide]': 'true',
      'filter[season.name][]': season,
      'isDetailed': '1',
      'page[number]': '0',
      'page[size]': '$size',
      'sort': sortDesc ? '-date' : 'date',
    };
    if (upcomingOnly) {
      params['filter[isUpcoming]'] = 'true';
    }
    final uri = Uri.parse(apiBase).replace(queryParameters: params);
    final response = await http
        .get(
          uri,
          headers: const {
            'User-Agent': 'SalonKiosk/1.0 (+local; Lausanne-Sport fixtures)',
            'Accept': 'application/vnd.api+json',
            'Accept-Language': 'fr-CH,fr;q=0.9',
          },
        )
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw StateError('LS API HTTP ${response.statusCode}');
    }
    return parseApiJson(response.body, upcomingOnly: upcomingOnly);
  }

  /// Visible pour tests.
  List<LsMatch> parseApiJson(String body, {bool upcomingOnly = true}) {
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) {
      throw StateError('LS API: JSON invalide');
    }
    final data = decoded['data'];
    if (data is! List) {
      throw StateError('LS API: pas de liste data');
    }
    final matches = <LsMatch>[];
    for (final raw in data) {
      if (raw is! Map) continue;
      final map = Map<String, dynamic>.from(raw);
      final parsed = _fromApiItem(map);
      if (parsed != null) matches.add(parsed);
    }
    matches.sort((a, b) => a.date.compareTo(b.date));
    for (final m in matches) {
      TeamLogoCache.prefetch(m.homeTeam, m.homeLogoUrl);
      TeamLogoCache.prefetch(m.awayTeam, m.awayLogoUrl);
    }
    if (!upcomingOnly) return matches;
    final cutoff = DateTime.now().subtract(const Duration(hours: 3));
    final upcoming = matches.where((m) => !m.date.isBefore(cutoff)).toList();
    return upcoming.isNotEmpty ? upcoming : matches;
  }

  static LsMatch? _fromApiItem(Map<String, dynamic> m) {
    final home = _clubName(m['homeClub']);
    final away = _clubName(m['guestClub']);
    if (home.isEmpty || away.isEmpty) return null;
    final date = _parseApiDate(m['date']?.toString() ?? '');
    if (date == null) return null;
    final venue = (m['arenaName']?.toString() ?? '').trim();
    final competition = _competitionName(m['soccerLeague']);
    final kickoff =
        '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    final status = (m['status']?.toString() ?? 'NOT STARTED').trim();
    final isLive = m['isLiveMatch'] == true ||
        status.toUpperCase().contains('LIVE') ||
        status.toUpperCase().contains('IN_PLAY') ||
        status.toUpperCase().contains('1ST') ||
        status.toUpperCase().contains('2ND') ||
        status.toUpperCase().contains('HALF');
    return LsMatch(
      id: m['id']?.toString(),
      competition: competition,
      date: date,
      kickoff: kickoff,
      venue: venue,
      homeTeam: home,
      awayTeam: away,
      status: status,
      homeScore: _score(m['regularTimeHome']) ?? _score(m['halfTimeHome']),
      awayScore: _score(m['regularTimeGuest']) ?? _score(m['halfTimeGuest']),
      isLive: isLive,
      homeShort: _clubShort(m['homeClub']),
      awayShort: _clubShort(m['guestClub']),
      homeLogoUrl: _clubLogo(m['homeClub']),
      awayLogoUrl: _clubLogo(m['guestClub']),
    );
  }

  static int? _score(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse('$v');
  }

  static String _clubName(dynamic club) {
    if (club is! Map) return '';
    return (club['name']?.toString() ?? '').trim();
  }

  static String _clubShort(dynamic club) {
    if (club is! Map) return '';
    final short = (club['shortName']?.toString() ?? '').trim();
    if (short.isNotEmpty) return short;
    return _clubName(club);
  }

  static String _clubLogo(dynamic club) {
    if (club is! Map) return '';
    return (club['logo']?.toString() ?? '').trim();
  }

  static String _competitionName(dynamic league) {
    if (league is! Map) return '';
    final translations = league['translations'];
    if (translations is List && translations.isNotEmpty) {
      final first = translations.first;
      if (first is Map) {
        final name = (first['name']?.toString() ?? '').trim();
        if (name.isNotEmpty) return name;
      }
    }
    return (league['name']?.toString() ?? '').trim();
  }

  /// "2026-10-18 14:00:00" → DateTime local.
  static DateTime? _parseApiDate(String raw) {
    final cleaned = raw.trim().replaceFirst(' ', 'T');
    if (cleaned.isEmpty) return null;
    final parsed = DateTime.tryParse(cleaned);
    if (parsed == null) return null;
    if (cleaned.endsWith('Z') || cleaned.contains('+')) {
      return parsed.toLocal();
    }
    return parsed;
  }

  static bool _sameDay(DateTime a, DateTime day) =>
      a.year == day.year && a.month == day.month && a.day == day.day;

  /// Saison suisse juillet → juin (ex. oct 2026 → 2026/2027).
  static String currentSeason([DateTime? now]) {
    final n = now ?? DateTime.now();
    final start = n.month >= 7 ? n.year : n.year - 1;
    return '$start/${start + 1}';
  }

  static String formatChipDate(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(d.year, d.month, d.day);
    final diff = day.difference(today).inDays;
    if (diff == 0) return "Aujourd'hui";
    if (diff == 1) return 'Demain';
    return DateFormat('EEE d MMM', 'fr_FR').format(d);
  }

  static String formatShortDate(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(d.year, d.month, d.day);
    final diff = day.difference(today).inDays;
    if (diff == 0) return "Auj.";
    if (diff == 1) return 'Dem.';
    return DateFormat('d MMM', 'fr_FR').format(d);
  }

  static String shortCompetition(String raw) {
    final s = raw.toLowerCase();
    if (s.contains('super league') || s.contains('brack')) return 'BSL';
    if (s.contains('coupe') || s.contains('cup') || s.contains('schweizer')) {
      return 'Coupe';
    }
    if (s.contains('conference') || s.contains('europa') || s.contains('uefa')) {
      return 'UEFA';
    }
    if (raw.trim().isEmpty) return '';
    return raw.length > 10 ? '${raw.substring(0, 9)}…' : raw;
  }
}
