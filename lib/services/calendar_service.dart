import 'package:http/http.dart' as http;

import '../models.dart';

class CalendarService {
  Future<List<CalendarEvent>> fetch(AppConfig config) async {
    final sources = config.effectiveCalendars
        .where((c) => c.url.trim().isNotEmpty)
        .toList();
    if (sources.isEmpty) {
      return _demo(DateTime.now());
    }

    final now = DateTime.now();
    final all = <CalendarEvent>[];
    for (final source in sources) {
      try {
        var url =
            source.url.trim().replaceFirst(RegExp(r'^webcal://'), 'https://');
        final response = await http.get(Uri.parse(url)).timeout(
              const Duration(seconds: 10),
            );
        if (response.statusCode != 200) {
          throw Exception('${source.name} ${response.statusCode}');
        }
        all.addAll(
          parseIcs(
            response.body,
            now,
            label: source.label,
            calendarName: source.name,
          ),
        );
      } catch (error) {
        all.add(
          CalendarEvent(
            start: now,
            title: 'Erreur ${source.name}: $error',
            label: source.label,
            calendarName: source.name,
          ),
        );
      }
    }

    all.sort((a, b) => a.start.compareTo(b.start));
    return all.take(12).toList();
  }

  List<CalendarEvent> _demo(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    return [
      CalendarEvent(
        start: today.add(const Duration(hours: 9)),
        title: 'Ajoute tes agendas iCal (perso / famille) sur :8080',
        label: 'perso',
        calendarName: 'Perso',
      ),
      CalendarEvent(
        start: today.add(const Duration(hours: 19, minutes: 30)),
        title: 'Exemple famille — soirée',
        label: 'famille',
        calendarName: 'Famille',
      ),
    ];
  }

  static List<CalendarEvent> parseIcs(
    String raw,
    DateTime now, {
    String label = 'perso',
    String calendarName = '',
  }) {
    final unfolded = raw.replaceAll(RegExp(r'\r?\n[ \t]'), '');
    final blocks = unfolded.split('BEGIN:VEVENT');
    final events = <CalendarEvent>[];
    final horizon = now.add(const Duration(days: 7));

    for (final block in blocks.skip(1)) {
      final body = block.split('END:VEVENT').first;
      final summary = _value(body, 'SUMMARY') ?? 'Sans titre';
      final startLine = _line(body, 'DTSTART');
      if (startLine == null) continue;
      final parsed = _parseDate(startLine);
      if (parsed == null) continue;
      final rrule = _value(body, 'RRULE');
      if (rrule != null && rrule.isNotEmpty) {
        events.addAll(
          _expandRrule(
            seed: parsed.start,
            allDay: parsed.allDay,
            rrule: rrule,
            now: now,
            horizon: horizon,
            title: _unescape(summary),
            label: label,
            calendarName: calendarName,
          ),
        );
      } else {
        if (parsed.end.isBefore(now) || parsed.start.isAfter(horizon)) continue;
        events.add(
          CalendarEvent(
            start: parsed.start,
            title: _unescape(summary),
            allDay: parsed.allDay,
            label: label,
            calendarName: calendarName,
          ),
        );
      }
    }

    events.sort((a, b) => a.start.compareTo(b.start));
    return events;
  }

  static List<CalendarEvent> _expandRrule({
    required DateTime seed,
    required bool allDay,
    required String rrule,
    required DateTime now,
    required DateTime horizon,
    required String title,
    required String label,
    required String calendarName,
  }) {
    final parts = <String, String>{};
    for (final chunk in rrule.split(';')) {
      final i = chunk.indexOf('=');
      if (i <= 0) continue;
      parts[chunk.substring(0, i).toUpperCase()] = chunk.substring(i + 1);
    }
    final freq = parts['FREQ']?.toUpperCase();
    if (freq != 'DAILY' && freq != 'WEEKLY') return const [];

    final interval = int.tryParse(parts['INTERVAL'] ?? '1') ?? 1;
    final count = int.tryParse(parts['COUNT'] ?? '');
    DateTime? until;
    final untilRaw = parts['UNTIL'];
    if (untilRaw != null) {
      until = untilRaw.length == 8
          ? _parseDateOnly(untilRaw)
          : _parseDateTime(untilRaw);
    }

    final weekdays = <int>{};
    final byday = parts['BYDAY'];
    if (byday != null && byday.isNotEmpty) {
      for (final token in byday.split(',')) {
        final day = _weekdayFromToken(token.trim().toUpperCase());
        if (day != null) weekdays.add(day);
      }
    }
    if (freq == 'WEEKLY' && weekdays.isEmpty) {
      weekdays.add(seed.weekday);
    }

    final out = <CalendarEvent>[];
    var emitted = 0;
    // Remonte un peu avant now pour ne pas rater l'occurrence du jour.
    var cursor = DateTime(
      seed.year,
      seed.month,
      seed.day,
      allDay ? 0 : seed.hour,
      allDay ? 0 : seed.minute,
      allDay ? 0 : seed.second,
    );
    if (cursor.isAfter(now.add(const Duration(days: 1)))) {
      // Seed futur hors horizon proche : on part du seed.
    } else if (cursor.isBefore(now.subtract(const Duration(days: 14)))) {
      cursor = DateTime(
        now.year,
        now.month,
        now.day,
        allDay ? 0 : seed.hour,
        allDay ? 0 : seed.minute,
        allDay ? 0 : seed.second,
      ).subtract(Duration(days: freq == 'WEEKLY' ? 7 : interval));
    }

    // Limite de sécurité.
    for (var i = 0; i < 400 && emitted < (count ?? 40); i++) {
      if (until != null && cursor.isAfter(until)) break;
      if (cursor.isAfter(horizon)) break;

      final matchesDay =
          freq == 'DAILY' || weekdays.contains(cursor.weekday);
      if (matchesDay) {
        final end = allDay ? cursor.add(const Duration(days: 1)) : cursor;
        if (!end.isBefore(now) && !cursor.isAfter(horizon)) {
          out.add(
            CalendarEvent(
              start: cursor,
              title: title,
              allDay: allDay,
              label: label,
              calendarName: calendarName,
            ),
          );
          emitted++;
          if (count != null && emitted >= count) break;
        }
      }

      if (freq == 'DAILY') {
        cursor = cursor.add(Duration(days: interval));
      } else {
        cursor = cursor.add(const Duration(days: 1));
        // Pour WEEKLY + INTERVAL>1 : saute les semaines après un cycle complet.
        if (interval > 1 && cursor.weekday == DateTime.monday) {
          final weeksFromSeed =
              cursor.difference(DateTime(seed.year, seed.month, seed.day)).inDays ~/
                  7;
          if (weeksFromSeed % interval != 0) {
            cursor = cursor.add(Duration(days: 7 * (interval - 1)));
          }
        }
      }
    }
    return out;
  }

  static int? _weekdayFromToken(String token) {
    // Ignore prefixes type 1MO / -1FR
    final code = token.replaceAll(RegExp(r'[^A-Z]'), '');
    const map = {
      'MO': DateTime.monday,
      'TU': DateTime.tuesday,
      'WE': DateTime.wednesday,
      'TH': DateTime.thursday,
      'FR': DateTime.friday,
      'SA': DateTime.saturday,
      'SU': DateTime.sunday,
    };
    return map[code];
  }

  static String? _value(String body, String key) {
    final line = _line(body, key);
    if (line == null) return null;
    final idx = line.indexOf(':');
    return idx < 0 ? null : line.substring(idx + 1).trim();
  }

  static String? _line(String body, String key) {
    for (final line in body.split(RegExp(r'\r?\n'))) {
      if (line.startsWith('$key:') || line.startsWith('$key;')) return line;
    }
    return null;
  }

  static ({DateTime start, DateTime end, bool allDay})? _parseDate(String line) {
    final idx = line.indexOf(':');
    if (idx < 0) return null;
    final spec = line.substring(0, idx);
    final value = line.substring(idx + 1).trim();
    final allDay = spec.contains('VALUE=DATE') ||
        (value.length == 8 && !value.contains('T'));
    final start = allDay ? _parseDateOnly(value) : _parseDateTime(value);
    if (start == null) return null;
    final end = allDay ? start.add(const Duration(days: 1)) : start;
    return (start: start, end: end, allDay: allDay);
  }

  static DateTime? _parseDateOnly(String value) {
    if (value.length < 8) return null;
    final y = int.tryParse(value.substring(0, 4));
    final m = int.tryParse(value.substring(4, 6));
    final d = int.tryParse(value.substring(6, 8));
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }

  static DateTime? _parseDateTime(String value) {
    final compact = value.replaceAll('-', '').replaceAll(':', '');
    if (compact.length < 15) return null;
    final y = int.tryParse(compact.substring(0, 4));
    final m = int.tryParse(compact.substring(4, 6));
    final d = int.tryParse(compact.substring(6, 8));
    final h = int.tryParse(compact.substring(9, 11));
    final min = int.tryParse(compact.substring(11, 13));
    final s = int.tryParse(compact.substring(13, 15)) ?? 0;
    if (y == null || m == null || d == null || h == null || min == null) {
      return null;
    }
    if (compact.endsWith('Z')) {
      return DateTime.utc(y, m, d, h, min, s).toLocal();
    }
    return DateTime(y, m, d, h, min, s);
  }

  static String _unescape(String value) {
    return value
        .replaceAll(r'\n', ' ')
        .replaceAll(r'\,', ',')
        .replaceAll(r'\;', ';')
        .replaceAll(r'\\', r'\');
  }
}
