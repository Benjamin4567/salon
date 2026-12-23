import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models.dart';
import 'agenda_helpers.dart';

class CalendarFetchResult {
  const CalendarFetchResult({
    this.events = const [],
    this.errors = const [],
  });

  final List<CalendarEvent> events;

  /// Messages courts en français (ex. « Impossible de joindre « Team Maman » »).
  final List<String> errors;
}

class CalendarService {
  Future<List<CalendarEvent>> fetch(AppConfig config) async {
    return (await fetchDetailed(config)).events;
  }

  Future<CalendarFetchResult> fetchDetailed(AppConfig config) async {
    final sources = config.effectiveCalendars
        .where((c) => c.url.trim().isNotEmpty)
        .toList();
    if (sources.isEmpty) {
      return CalendarFetchResult(events: _demo(DateTime.now()));
    }

    final now = DateTime.now();
    final parts = await Future.wait(
      sources.map((source) => _fetchOne(source, now)),
    );
    final all = <CalendarEvent>[
      for (final p in parts) ...p.events,
    ];
    final errors = <String>[
      for (final p in parts)
        if (p.error != null) p.error!,
    ];

    return CalendarFetchResult(
      events: capEvents(all, now: now),
      errors: errors,
    );
  }

  /// Plafond de sécurité. L’ancien `take(400)` après un tri croissant
  /// gardait janvier–novembre et coupait les rendez-vous en cours.
  static const maxDisplayedEvents = 12000;

  static List<CalendarEvent> capEvents(
    List<CalendarEvent> events, {
    required DateTime now,
    int max = maxDisplayedEvents,
  }) {
    final sorted = [...events]..sort((a, b) => a.start.compareTo(b.start));
    if (sorted.length <= max) return sorted;

    final today = DateTime(now.year, now.month, now.day);
    final current = <CalendarEvent>[];
    final past = <CalendarEvent>[];
    for (final e in sorted) {
      if (!AgendaHelpers.lastInclusiveDay(e).isBefore(today)) {
        current.add(e);
      } else {
        past.add(e);
      }
    }
    if (current.length >= max) {
      return current.take(max).toList();
    }
    final keepPastCount = max - current.length;
    final keepPast = past.length <= keepPastCount
        ? past
        : past.sublist(past.length - keepPastCount);
    final out = [...keepPast, ...current]
      ..sort((a, b) => a.start.compareTo(b.start));
    return out;
  }

  Future<({List<CalendarEvent> events, String? error})> _fetchOne(
    CalendarSource source,
    DateTime now,
  ) async {
    final url =
        source.url.trim().replaceFirst(RegExp(r'^webcal://'), 'https://');
    Object? lastError;
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final response = await http
            .get(
              Uri.parse(url),
              headers: const {
                'User-Agent': 'SalonKiosk/1.0',
                'Accept': 'text/calendar, text/plain, */*',
              },
            )
            .timeout(const Duration(seconds: 22));
        if (response.statusCode != 200) {
          throw _HttpStatus(response.statusCode);
        }
        return (
          events: parseIcs(
            response.body,
            now,
            label: source.label,
            calendarName: source.name,
          ),
          error: null,
        );
      } catch (error) {
        lastError = error;
        if (attempt == 0) {
          await Future<void>.delayed(const Duration(milliseconds: 600));
        }
      }
    }
    final msg = friendlyError(source.name, lastError);
    debugPrint('Agenda « ${source.name} »: $lastError → $msg');
    return (events: const <CalendarEvent>[], error: msg);
  }

  /// Message lisible pour le mural (jamais de TimeoutException brut).
  static String friendlyError(String calendarName, Object? error) {
    final name = calendarName.trim().isEmpty ? 'Agenda' : calendarName.trim();
    if (error == null) {
      return 'Impossible de charger « $name »';
    }
    if (error is TimeoutException) {
      return '« $name » ne répond pas (délai dépassé)';
    }
    if (error is SocketException) {
      final m = (error.message).toLowerCase();
      if (m.contains('failed host lookup') || m.contains('name or service')) {
        return '« $name » : serveur introuvable';
      }
      return '« $name » : pas de réseau';
    }
    if (error is HandshakeException) {
      return '« $name » : connexion sécurisée impossible';
    }
    if (error is _HttpStatus) {
      return switch (error.code) {
        401 || 403 => '« $name » : accès refusé (lien iCal à vérifier)',
        404 => '« $name » : lien iCal introuvable',
        >= 500 => '« $name » : serveur calendrier indisponible',
        _ => '« $name » : erreur de téléchargement (${error.code})',
      };
    }
    final raw = '$error'.toLowerCase();
    if (raw.contains('timeout')) {
      return '« $name » ne répond pas (délai dépassé)';
    }
    if (raw.contains('socket') || raw.contains('network')) {
      return '« $name » : pas de réseau';
    }
    if (raw.contains('handshake') || raw.contains('certificate')) {
      return '« $name » : connexion sécurisée impossible';
    }
    if (raw.contains('format') || raw.contains('ics')) {
      return '« $name » : fichier calendrier invalide';
    }
    return 'Impossible de charger « $name »';
  }

  List<CalendarEvent> _demo(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    return [
      CalendarEvent(
        start: today.add(const Duration(hours: 9)),
        title: 'Ajoute tes agendas iCal sur :8080',
        label: 'perso',
        calendarName: 'Perso',
      ),
      CalendarEvent(
        start: today.add(const Duration(hours: 19, minutes: 30)),
        end: today.add(const Duration(hours: 22)),
        title: 'Exemple — soirée',
        label: 'famille',
        calendarName: 'Famille',
        location: 'Bercher, Suisse',
        description: 'Événement de démo avec lieu.',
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
    final horizon = now.add(const Duration(days: 400));
    final rangeStart = DateTime(now.year, 1, 1);

    for (final block in blocks.skip(1)) {
      final body = block.split('END:VEVENT').first;
      final summary = _value(body, 'SUMMARY') ?? 'Sans titre';
      final startLine = _line(body, 'DTSTART');
      if (startLine == null) continue;
      final parsed = _parseDate(startLine);
      if (parsed == null) continue;
      final endLine = _line(body, 'DTEND');
      DateTime? end;
      if (endLine != null) {
        end = _parseDate(endLine)?.start;
      }
      end ??= parsed.allDay
          ? parsed.start.add(const Duration(days: 1))
          : parsed.end;
      final fields = _eventFields(body);
      final rrule = _value(body, 'RRULE');
      if (rrule != null && rrule.isNotEmpty) {
        final duration = end.difference(parsed.start);
        events.addAll(
          _expandRrule(
            seed: parsed.start,
            allDay: parsed.allDay,
            duration: duration,
            rrule: rrule,
            now: now,
            horizon: horizon,
            title: _unescape(summary),
            label: label,
            calendarName: calendarName,
            fields: fields,
          ),
        );
      } else {
        // Garde l’année en cours (vues mois / année) + horizon proche.
        if (end.isBefore(rangeStart) || parsed.start.isAfter(horizon)) {
          continue;
        }
        events.add(
          CalendarEvent(
            start: parsed.start,
            end: end,
            title: _unescape(summary),
            allDay: parsed.allDay,
            label: label,
            calendarName: calendarName,
            location: fields.location,
            description: fields.description,
            uid: fields.uid,
            status: fields.status,
            url: fields.url,
            organizer: fields.organizer,
            categories: fields.categories,
            geoLat: fields.geoLat,
            geoLon: fields.geoLon,
          ),
        );
      }
    }

    events.sort((a, b) => a.start.compareTo(b.start));
    return events;
  }

  static ({
    String location,
    String description,
    String uid,
    String status,
    String url,
    String organizer,
    String categories,
    double? geoLat,
    double? geoLon,
  }) _eventFields(String body) {
    final geo = _parseGeo(_value(body, 'GEO'));
    return (
      location: _unescape(_value(body, 'LOCATION') ?? ''),
      description: _plainText(_unescape(_value(body, 'DESCRIPTION') ?? '')),
      uid: (_value(body, 'UID') ?? '').trim(),
      status: (_value(body, 'STATUS') ?? '').trim(),
      url: (_value(body, 'URL') ?? '').trim(),
      organizer: _organizerLabel(_value(body, 'ORGANIZER') ?? ''),
      categories: _unescape(_value(body, 'CATEGORIES') ?? ''),
      geoLat: geo?.$1,
      geoLon: geo?.$2,
    );
  }

  static (double, double)? _parseGeo(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final parts = raw.trim().split(RegExp(r'[;,]\s*'));
    if (parts.length < 2) return null;
    final lat = double.tryParse(parts[0]);
    final lon = double.tryParse(parts[1]);
    if (lat == null || lon == null) return null;
    return (lat, lon);
  }

  static String _organizerLabel(String raw) {
    final m = RegExp(r'CN=([^:;]+)').firstMatch(raw);
    if (m != null) return _unescape(m.group(1)!.trim());
    return raw
        .replaceFirst(RegExp(r'^MAILTO:', caseSensitive: false), '')
        .trim();
  }

  static String _plainText(String raw) {
    var s = raw
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'</p>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"');
    s = s.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
    return s;
  }

  static List<CalendarEvent> _expandRrule({
    required DateTime seed,
    required bool allDay,
    required Duration duration,
    required String rrule,
    required DateTime now,
    required DateTime horizon,
    required String title,
    required String label,
    required String calendarName,
    required ({
      String location,
      String description,
      String uid,
      String status,
      String url,
      String organizer,
      String categories,
      double? geoLat,
      double? geoLon,
    }) fields,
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
    } else if (cursor.isBefore(DateTime(now.year, 1, 1))) {
      cursor = DateTime(
        now.year,
        1,
        1,
        allDay ? 0 : seed.hour,
        allDay ? 0 : seed.minute,
        allDay ? 0 : seed.second,
      );
    }

    // Limite de sécurité.
    for (var i = 0; i < 800 && emitted < (count ?? 120); i++) {
      if (until != null && cursor.isAfter(until)) break;
      if (cursor.isAfter(horizon)) break;

      final matchesDay =
          freq == 'DAILY' || weekdays.contains(cursor.weekday);
      if (matchesDay) {
        final end = cursor.add(duration);
        final rangeStart = DateTime(now.year, 1, 1);
        if (!end.isBefore(rangeStart) && !cursor.isAfter(horizon)) {
          out.add(
            CalendarEvent(
              start: cursor,
              end: end,
              title: title,
              allDay: allDay,
              label: label,
              calendarName: calendarName,
              location: fields.location,
              description: fields.description,
              uid: fields.uid,
              status: fields.status,
              url: fields.url,
              organizer: fields.organizer,
              categories: fields.categories,
              geoLat: fields.geoLat,
              geoLon: fields.geoLon,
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

class _HttpStatus implements Exception {
  _HttpStatus(this.code);
  final int code;
  @override
  String toString() => 'HTTP $code';
}
