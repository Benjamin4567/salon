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

  /// Dernier résultat + live + prochains (comme Fribourg).
  Future<List<LsMatch>> fetch() async {
    final season = await _fetchPage(upcomingOnly: false, size: 40);
    return _pickRecentAndUpcoming(season);
  }

  /// Dernier match terminé (48 h) + live + à venir.
  List<LsMatch> _pickRecentAndUpcoming(
    List<LsMatch> all, {
    DateTime? now,
    int maxUpcoming = 8,
  }) {
    final n = now ?? DateTime.now();
    final recentCutoff = n.subtract(const Duration(hours: 48));
    final live = all.where((m) => m.isLive).toList();
    final upcoming = all
        .where(
          (m) =>
              !m.isFinished &&
              !m.isLive &&
              !m.date.isBefore(n.subtract(const Duration(hours: 3))),
        )
        .take(maxUpcoming)
        .toList();
    final recent = all
        .where((m) => m.isFinished && m.date.isAfter(recentCutoff))
        .toList();
    // Si aucun résultat dans les 48 h, garde quand même le dernier terminé.
    final lastFinished = recent.isNotEmpty
        ? recent.last
        : () {
            final finished = all.where((m) => m.isFinished).toList();
            return finished.isEmpty ? null : finished.last;
          }();
    final out = <LsMatch>[
      if (lastFinished != null) lastFinished,
      ...live,
      ...upcoming,
    ];
    final seen = <String>{};
    final unique = <LsMatch>[];
    for (final m in out) {
      final key =
          m.id ?? '${m.date.toIso8601String()}|${m.homeTeam}|${m.awayTeam}';
      if (seen.add(key)) unique.add(m);
    }
    unique.sort((a, b) => a.date.compareTo(b.date));
    return unique;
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
    final isHomeLs = home.toLowerCase().contains('lausanne');
    final homeScore =
        _score(m['regularTimeHome']) ?? _score(m['halfTimeHome']);
    final awayScore =
        _score(m['regularTimeGuest']) ?? _score(m['halfTimeGuest']);
    // L’API Aico renvoie souvent isLiveMatch=true même pour NOT STARTED /
    // FINISHED — on ne s’y fie pas. Statut + heuristique score/heure.
    final isLive = _deriveIsLive(
      status,
      date: date,
      hasScore: homeScore != null && awayScore != null,
    );
    return LsMatch(
      id: m['id']?.toString(),
      competition: competition,
      date: date,
      kickoff: kickoff,
      venue: venue,
      homeTeam: home,
      awayTeam: away,
      status: status,
      homeScore: homeScore,
      awayScore: awayScore,
      isLive: isLive,
      homeShort: _clubShort(m['homeClub']),
      awayShort: _clubShort(m['guestClub']),
      homeLogoUrl: _clubLogo(m['homeClub']),
      awayLogoUrl: _clubLogo(m['guestClub']),
      lastOwnScorer: _lastOwnScorer(m, isHomeLs: isHomeLs),
      goalEvents: _parseGoals(m),
      cardEvents: _parseCards(m),
      substitutionEvents: _parseSubs(m),
      firstHalfStartTime: _parseApiDate(m['firstHalfStartTime']?.toString() ?? ''),
      firstHalfEndTime: _parseApiDate(m['firstHalfEndTime']?.toString() ?? ''),
      secondHalfStartTime:
          _parseApiDate(m['secondHalfStartTime']?.toString() ?? ''),
      secondHalfEndTime: _parseApiDate(m['secondHalfEndTime']?.toString() ?? ''),
    );
  }

  static List<LsGoalEvent> _parseGoals(Map<String, dynamic> m) {
    final detail = m['soccerMatchDetail'];
    if (detail is! Map) return const [];
    final raw = detail['goalEvents'];
    if (raw is! List) return const [];
    final out = <LsGoalEvent>[];
    for (final e in raw) {
      if (e is! Map) continue;
      if (e['isCancelled'] == true) continue;
      final id = e['id']?.toString() ?? '';
      final scorer = (e['scorerName']?.toString() ?? '').trim();
      if (id.isEmpty || scorer.isEmpty) continue;
      out.add(
        LsGoalEvent(
          id: id,
          minute: (e['goalTimeMin']?.toString() ?? '').trim(),
          scorerName: scorer,
          teamName: (e['contestantName']?.toString() ?? '').trim(),
          isHomeClub: e['isHomeClub'] == true,
          type: (e['type']?.toString() ?? 'G').trim(),
          assistName: (e['assistPlayerName']?.toString() ?? '').trim(),
          homeScore: _score(e['homeScore']),
          awayScore: _score(e['guestScore']),
        ),
      );
    }
    return out;
  }

  static List<LsCardEvent> _parseCards(Map<String, dynamic> m) {
    final detail = m['soccerMatchDetail'];
    if (detail is! Map) return const [];
    final raw = detail['cardEvents'];
    if (raw is! List) return const [];
    final out = <LsCardEvent>[];
    for (final e in raw) {
      if (e is! Map) continue;
      final id = e['id']?.toString() ?? '';
      final player = (e['playerName']?.toString() ?? '').trim();
      if (id.isEmpty || player.isEmpty) continue;
      out.add(
        LsCardEvent(
          id: id,
          minute: (e['cardTimeMin']?.toString() ?? '').trim(),
          type: (e['type']?.toString() ?? 'YC').trim(),
          playerName: player,
          teamName: (e['contestantName']?.toString() ?? '').trim(),
          isHomeClub: e['isHomeClub'] == true,
          reason: (e['cardReason']?.toString() ?? '').trim(),
          isCancelled: e['isCancelled'] == true,
        ),
      );
    }
    return out;
  }

  static List<LsSubEvent> _parseSubs(Map<String, dynamic> m) {
    final detail = m['soccerMatchDetail'];
    if (detail is! Map) return const [];
    final raw = detail['substitutionEvents'];
    if (raw is! List) return const [];
    final out = <LsSubEvent>[];
    for (final e in raw) {
      if (e is! Map) continue;
      final id = e['id']?.toString() ?? '';
      final on = (e['playerOnName']?.toString() ?? '').trim();
      final off = (e['playerOffName']?.toString() ?? '').trim();
      if (id.isEmpty || (on.isEmpty && off.isEmpty)) continue;
      out.add(
        LsSubEvent(
          id: id,
          minute: (e['substitutionTimeMin']?.toString() ?? '').trim(),
          playerOn: on,
          playerOff: off,
          teamName: (e['contestantName']?.toString() ?? '').trim(),
          isHomeClub: e['isHomeClub'] == true,
          reason: (e['subReason']?.toString() ?? '').trim(),
        ),
      );
    }
    return out;
  }

  /// Dernier buteur LS depuis soccerMatchDetail.goalEvents.
  static String? _lastOwnScorer(
    Map<String, dynamic> m, {
    required bool isHomeLs,
  }) {
    final detail = m['soccerMatchDetail'];
    if (detail is! Map) return null;
    final raw = detail['goalEvents'];
    if (raw is! List || raw.isEmpty) return null;
    String? last;
    for (final e in raw) {
      if (e is! Map) continue;
      if (e['isCancelled'] == true) continue;
      final type = (e['type']?.toString() ?? 'G').toUpperCase();
      if (type == 'OG') continue; // CSC : pas « notre » buteur
      final isHomeGoal = e['isHomeClub'] == true;
      final ours = isHomeLs ? isHomeGoal : !isHomeGoal;
      if (!ours) continue;
      final name = (e['scorerName']?.toString() ?? '').trim();
      if (name.isNotEmpty) last = name;
    }
    return last;
  }

  /// Statuts « en cours » (ignore le bool isLiveMatch cassé de l’API).
  static bool _deriveIsLive(
    String status, {
    required DateTime date,
    required bool hasScore,
  }) {
    final s = status.toUpperCase().trim();
    if (s.contains('FINISHED') ||
        s.contains('ENDED') ||
        s.contains('CANCEL') ||
        s.contains('POSTPON') ||
        s.contains('ABANDON') ||
        s.contains('AWARDED')) {
      return false;
    }
    if (s.contains('LIVE') ||
        s.contains('IN_PLAY') ||
        s.contains('IN PLAY') ||
        s.contains('1ST') ||
        s.contains('2ND') ||
        s.contains('HALF') ||
        s.contains('PAUSE') ||
        s.contains('HT') ||
        s.contains('ET') ||
        s.contains('PEN') ||
        s == 'PLAYING' ||
        s == 'STARTED') {
      return true;
    }
    // Secours Coupe / API floue : score déjà là, match commencé < ~2h45.
    if (hasScore) {
      final elapsed = DateTime.now().difference(date);
      if (!elapsed.isNegative && elapsed < const Duration(hours: 2, minutes: 45)) {
        return true;
      }
    }
    return false;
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
    if (diff == 0) return 'Auj.';
    if (diff == 1) return 'Dem.';
    // Jour + date : « mar. 19 déc. »
    return DateFormat('EEE d MMM', 'fr_FR').format(d);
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
