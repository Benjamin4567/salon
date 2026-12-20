import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models.dart';

/// Coupe du monde de ski alpin.
///
/// Calendrier : flux iCal public FIS.
/// Classement : page résultats officielle une fois publiée.
class AlpineSkiService {
  static const _icsBase =
      'https://www.fis-ski.com/DB/services/public/icalendar-feed-fis-events.html';
  static const _resultsBase = 'https://www.fis-ski.com/DB/general/results.html';
  static const _headers = {
    'User-Agent': 'SalonKiosk/1.0 (salon mural; alpine world cup)',
    'Accept': 'text/calendar,text/html,*/*',
    'Accept-Language': 'fr-CH,fr;q=0.9,en;q=0.8',
  };

  List<AlpineSkiRace>? _cache;
  DateTime? _cacheAt;
  DateTime? _liveAt;

  static int seasonCode([DateTime? now]) {
    final n = now ?? DateTime.now();
    return n.month >= 7 ? n.year + 1 : n.year;
  }

  Future<List<AlpineSkiRace>> fetchWorldCup({bool force = false}) async {
    final now = DateTime.now();
    if (!force &&
        _cache != null &&
        _cacheAt != null &&
        now.difference(_cacheAt!) < const Duration(minutes: 15)) {
      return _cache!;
    }
    final races = await _loadRaces(enrichRecent: true);
    _cache = races;
    _cacheAt = now;
    _liveAt = now;
    return races;
  }

  Future<List<AlpineSkiRace>> fetchLiveSnapshot() async {
    final now = DateTime.now();
    if (_cache != null &&
        _liveAt != null &&
        now.difference(_liveAt!) < const Duration(seconds: 25)) {
      return _cache!;
    }
    if (_cache == null ||
        _cacheAt == null ||
        now.difference(_cacheAt!) > const Duration(minutes: 15)) {
      return fetchWorldCup(force: true);
    }
    final refreshed = await _refreshStatuses(_cache!, enrichRecent: false);
    _cache = refreshed;
    _liveAt = now;
    return refreshed;
  }

  List<AlpineSkiRace> liveRaces([List<AlpineSkiRace>? races]) {
    final src = races ?? _cache ?? const <AlpineSkiRace>[];
    return src.where((r) => r.isLive && !r.isCancelled).toList();
  }

  Future<List<AlpineSkiRace>> _loadRaces({required bool enrichRecent}) async {
    final season = seasonCode();
    final ics = await _get(
      '$_icsBase?seasoncode=$season&sectorcode=AL&categorycode=WC',
    );
    return _refreshStatuses(parseIcs(ics), enrichRecent: enrichRecent);
  }

  Future<List<AlpineSkiRace>> _refreshStatuses(
    List<AlpineSkiRace> races, {
    required bool enrichRecent,
  }) async {
    final now = DateTime.now().toUtc();
    final recentCut = DateTime.now().subtract(const Duration(days: 3));
    final out = <AlpineSkiRace>[];
    for (final race in races) {
      var next = applyClock(race, now: now);
      final recent = !next.date.isBefore(
        DateTime(recentCut.year, recentCut.month, recentCut.day),
      );
      final shouldEnrich = next.raceId.isNotEmpty &&
          !next.isCancelled &&
          (next.isToday ||
              next.isLive ||
              (enrichRecent && next.isFinished && recent));
      if (shouldEnrich) {
        try {
          next = await _enrichResults(next);
        } catch (_) {}
      }
      out.add(next);
    }
    return _pickVisible(out);
  }

  Future<AlpineSkiRace> _enrichResults(AlpineSkiRace race) async {
    final html = await _get(
      '$_resultsBase?sectorcode=AL&raceid=${race.raceId}',
    );
    final title = _title(html).toLowerCase();
    if (title.contains('start list')) {
      // Course encore en piste : garder le live même après DTEND.
      if (race.isLive || stillInLiveWindow(race)) {
        return applyClock(
          race,
          now: DateTime.now().toUtc(),
          forceLiveIfStarted: true,
        );
      }
      return race;
    }
    if (!title.contains('result')) {
      return race;
    }
    final results = parseResults(html);
    if (results.isEmpty) return race;
    return race.copyWith(
      results: results,
      isFinished: true,
      isLive: false,
      status: 'finished',
      runLabel: '',
    );
  }

  static bool stillInLiveWindow(AlpineSkiRace race, {DateTime? now}) {
    if (race.isCancelled || race.startUtc == null || race.endUtc == null) {
      return false;
    }
    final utcNow = (now ?? DateTime.now()).toUtc();
    return !utcNow
            .isBefore(race.startUtc!.subtract(const Duration(minutes: 10))) &&
        !utcNow.isAfter(race.endUtc!.add(const Duration(hours: 3)));
  }

  Future<String> _get(String url) async {
    final res = await http
        .get(Uri.parse(url), headers: _headers)
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) {
      throw StateError('FIS HTTP ${res.statusCode}');
    }
    return utf8.decode(res.bodyBytes);
  }

  static List<AlpineSkiRace> _pickVisible(List<AlpineSkiRace> all) {
    final now = DateTime.now();
    final live = all.where((r) => r.isLive).toList();
    final today = all.where((r) => r.isToday && !r.isLive).toList();
    final upcoming = all
        .where(
          (r) =>
              !r.isFinished &&
              !r.isCancelled &&
              !r.isLive &&
              !r.isToday &&
              r.date.isAfter(now.subtract(const Duration(hours: 2))),
        )
        .take(12)
        .toList();
    final recent = all
        .where(
          (r) =>
              (r.isFinished || r.isCancelled) &&
              !r.date.isBefore(now.subtract(const Duration(days: 3))),
        )
        .toList();
    final out = <AlpineSkiRace>[];
    final seen = <String>{};
    for (final r in [...live, ...today, ...recent, ...upcoming]) {
      if (seen.add(r.raceId)) out.add(r);
    }
    out.sort((a, b) {
      if (a.isLive != b.isLive) return a.isLive ? -1 : 1;
      if (a.isToday != b.isToday) return a.isToday ? -1 : 1;
      return a.date.compareTo(b.date);
    });
    return out;
  }

  /// Visible pour tests.
  static List<AlpineSkiRace> parseIcs(String ics) {
    final unfolded = ics.replaceAll(RegExp(r'\r?\n[ \t]'), '');
    final blocks = unfolded.split('BEGIN:VEVENT');
    final out = <AlpineSkiRace>[];
    for (final block in blocks.skip(1)) {
      final body = block.split('END:VEVENT').first;
      final fields = <String, String>{};
      for (final rawLine in body.split(RegExp(r'\r?\n'))) {
        final line = rawLine.trim();
        if (line.isEmpty) continue;
        final idx = line.indexOf(':');
        if (idx <= 0) continue;
        final key = line.substring(0, idx).split(';').first.toUpperCase();
        fields[key] = line.substring(idx + 1);
      }
      final uid = fields['UID'] ?? '';
      final raceId = uid.replaceFirst(RegExp(r'^AL'), '');
      if (raceId.isEmpty || raceId == uid) continue;
      final start = _parseIcsUtc(fields['DTSTART'] ?? '');
      if (start == null) continue;
      final end = _parseIcsUtc(fields['DTEND'] ?? '') ??
          start.add(const Duration(hours: 4));
      final desc = _normalizeDesc(fields['DESCRIPTION'] ?? '');
      final summary = _unescape(fields['SUMMARY'] ?? '');
      final place = (fields['LOCATION'] ?? '').trim().isNotEmpty
          ? fields['LOCATION']!.trim()
          : summary.split('(').first.trim();
      final nationM = RegExp(r'\(([A-Z]{3})\)').firstMatch(summary);
      final gender = _field(desc, 'Gender');
      final discipline = _field(desc, 'Event');
      final run1 = _field(desc, 'Run 1 loc');
      final run2 = _field(desc, 'Run 2 loc');
      final cancelled = desc.toLowerCase().contains('cancelled') ||
          (fields['STATUS'] ?? '').toUpperCase() == 'CANCELLED';
      final local = start.toLocal();
      out.add(
        AlpineSkiRace(
          raceId: raceId,
          eventId: '',
          date: DateTime(local.year, local.month, local.day),
          place: place,
          nation: nationM?.group(1) ?? '',
          discipline: discipline.isEmpty ? 'Ski alpin' : discipline,
          gender: gender.toLowerCase().startsWith('w') ? 'W' : 'M',
          category: 'WC',
          startTime: run1,
          run2Time: run2,
          startUtc: start,
          endUtc: end,
          status: cancelled ? 'cancelled' : 'scheduled',
          isCancelled: cancelled,
        ),
      );
    }
    out.sort((a, b) => a.date.compareTo(b.date));
    return out;
  }

  static AlpineSkiRace applyClock(
    AlpineSkiRace race, {
    DateTime? now,
    bool forceLiveIfStarted = false,
  }) {
    if (race.isCancelled) {
      return race.copyWith(
        isLive: false,
        isFinished: false,
        status: 'cancelled',
        runLabel: '',
      );
    }
    if (race.startUtc == null || race.endUtc == null) return race;
    final utcNow = (now ?? DateTime.now()).toUtc();
    final started = !utcNow
        .isBefore(race.startUtc!.subtract(const Duration(minutes: 10)));
    final inWindow = started &&
        !utcNow.isAfter(race.endUtc!.add(const Duration(hours: 3)));
    final live = started &&
        !race.isCancelled &&
        (forceLiveIfStarted
            ? race.results.isEmpty
            : (!race.isFinished && inWindow));
    final finished = race.isFinished ||
        (!live && utcNow.isAfter(race.endUtc!.add(const Duration(hours: 3))));
    var run = '';
    if (live && race.run2Time.isNotEmpty) {
      final local = utcNow.toLocal();
      final parts = race.run2Time.split(':');
      if (parts.length == 2) {
        final h = int.tryParse(parts[0]) ?? 0;
        final m = int.tryParse(parts[1]) ?? 0;
        final run2Local = DateTime(local.year, local.month, local.day, h, m);
        run = local.isBefore(run2Local.subtract(const Duration(minutes: 5)))
            ? '1re manche'
            : '2e manche';
      }
    }
    return race.copyWith(
      isLive: live,
      isFinished: finished,
      status: live ? 'live' : (finished ? 'finished' : 'scheduled'),
      runLabel: run,
    );
  }

  static List<AlpineSkiResult> parseResults(String html) {
    final bodyIdx = html.indexOf('id="events-info-results"');
    final body = bodyIdx >= 0 ? html.substring(bodyIdx) : html;
    final out = <AlpineSkiResult>[];
    for (final row in body.split('class="table-row"').skip(1)) {
      if (!row.contains('athlete-name')) continue;
      final rankM =
          RegExp(r'justify-right pr-1 bold">\s*(\d+)').firstMatch(row);
      final nameM = RegExp(r'athlete-name">\s*([^<]+)').firstMatch(row);
      if (rankM == null || nameM == null) continue;
      final rank = int.tryParse(rankM.group(1)!) ?? 0;
      if (rank <= 0) continue;
      final nation = RegExp(r'country__name-short">\s*([A-Z]{3})')
              .firstMatch(row)
              ?.group(1) ??
          '';
      final time =
          RegExp(r'blue bold[^>]*>\s*([0-9:.]+)').firstMatch(row)?.group(1) ??
              '';
      final gapRaw = RegExp(
        r'justify-right bold">\s*\+([0-9]+\.[0-9]{2})',
      ).firstMatch(row)?.group(1);
      final gap = (rank == 1 || gapRaw == null) ? '' : '+$gapRaw';
      out.add(
        AlpineSkiResult(
          rank: rank,
          name: _prettyName(nameM.group(1)!.trim()),
          nation: nation,
          time: time.trim(),
          gap: gap,
        ),
      );
      if (out.length >= 10) break;
    }
    return out;
  }

  static DateTime? _parseIcsUtc(String raw) {
    final s = raw.trim();
    final m = RegExp(r'^(\d{4})(\d{2})(\d{2})T(\d{2})(\d{2})(\d{2})Z$')
        .firstMatch(s);
    if (m == null) return null;
    return DateTime.utc(
      int.parse(m.group(1)!),
      int.parse(m.group(2)!),
      int.parse(m.group(3)!),
      int.parse(m.group(4)!),
      int.parse(m.group(5)!),
      int.parse(m.group(6)!),
    );
  }

  static String _field(String desc, String key) {
    final m = RegExp(
      '$key:\\s*([^\\n]+)',
      caseSensitive: false,
    ).firstMatch(desc);
    return (m?.group(1) ?? '').trim();
  }

  /// FIS écrit parfois `\Event` au lieu de `\nEvent`.
  static String _normalizeDesc(String raw) {
    var text = _unescape(raw);
    text = text.replaceAllMapped(
      RegExp(r'\\(?=[A-Z])'),
      (_) => '\n',
    );
    return text;
  }

  static String _unescape(String raw) {
    return raw
        .replaceAll(r'\n', '\n')
        .replaceAll(r'\,', ',')
        .replaceAll(r'\;', ';')
        .replaceAll(r'\\', r'\');
  }

  static String _title(String html) {
    final m = RegExp(r'<title>(.*?)</title>', caseSensitive: false, dotAll: true)
        .firstMatch(html);
    return _strip(m?.group(1) ?? '');
  }

  static String _strip(String html) {
    return html
        .replaceAll(RegExp(r'<[^>]+>'), ' ')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String _prettyName(String raw) {
    final parts = raw.trim().split(RegExp(r'\s+'));
    if (parts.length < 2) return raw.trim();
    var i = 0;
    while (i < parts.length && parts[i] == parts[i].toUpperCase()) {
      i++;
    }
    if (i == 0 || i >= parts.length) {
      i = 1;
    }
    final last = parts.sublist(0, i).join(' ').toUpperCase();
    final first = parts.sublist(i).map((s) {
      if (s.isEmpty) return s;
      return s[0].toUpperCase() + s.substring(1).toLowerCase();
    }).join(' ');
    return '$first $last';
  }
}
