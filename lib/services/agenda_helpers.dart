import 'package:intl/intl.dart';

import '../models.dart';

/// Helpers agenda / countdown.
class AgendaHelpers {
  /// Nom d'agenda tel que saisi dans le portail (jamais la mention technique).
  static String calendarName(CalendarEvent e) {
    final n = e.calendarName.trim();
    return n.isEmpty ? 'Agenda' : n;
  }

  /// Noms d’agendas (après fusion « A · B »).
  static List<String> calendarNames(CalendarEvent e) {
    final raw = calendarName(e);
    return raw
        .split(' · ')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  static bool belongsToCalendar(CalendarEvent e, String calendar) {
    final want = calendar.trim();
    if (want.isEmpty) return true;
    return calendarNames(e).any((n) => n == want);
  }

  /// Fusionne les événements identiques (même titre + date/heure) issus
  /// de plusieurs agendas — affiche les noms joints (« Papa · Maman »).
  static List<CalendarEvent> dedupeIdentical(List<CalendarEvent> events) {
    if (events.length < 2) return events;
    final map = <String, CalendarEvent>{};
    final order = <String>[];
    for (final e in events) {
      final key = _dedupeKey(e);
      final existing = map[key];
      if (existing == null) {
        map[key] = e;
        order.add(key);
        continue;
      }
      final names = <String>{
        ...calendarNames(existing),
        ...calendarNames(e),
      };
      final joined = names.join(' · ');
      map[key] = existing.copyWith(
        calendarName: joined,
        // Conserve une description / lieu s’il manquait.
        location: existing.location.trim().isNotEmpty
            ? existing.location
            : e.location,
        description: existing.description.trim().isNotEmpty
            ? existing.description
            : e.description,
        end: existing.end ?? e.end,
      );
    }
    return [for (final k in order) map[k]!];
  }

  static String _dedupeKey(CalendarEvent e) {
    final title = e.title.trim().toLowerCase();
    final day =
        '${e.start.year}-${e.start.month.toString().padLeft(2, '0')}-${e.start.day.toString().padLeft(2, '0')}';
    if (e.allDay) return 'allday|$day|$title';
    final hm =
        '${e.start.hour.toString().padLeft(2, '0')}:${e.start.minute.toString().padLeft(2, '0')}';
    return 'timed|$day|$hm|$title';
  }

  static DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Dernier jour inclus. DTEND iCal (journée) est exclusif à minuit.
  static DateTime lastInclusiveDay(CalendarEvent e) {
    final startDay = dayOnly(e.start);
    final end = e.end;
    if (end == null) return startDay;
    var last = dayOnly(end);
    final endsAtMidnight = end.hour == 0 &&
        end.minute == 0 &&
        end.second == 0 &&
        end.millisecond == 0;
    if (endsAtMidnight && end.isAfter(e.start)) {
      last = last.subtract(const Duration(days: 1));
    }
    return last.isBefore(startDay) ? startDay : last;
  }

  static bool occursOn(CalendarEvent e, DateTime day) {
    final d = dayOnly(day);
    return !d.isBefore(dayOnly(e.start)) && !d.isAfter(lastInclusiveDay(e));
  }

  static bool isMultiDay(CalendarEvent e) =>
      lastInclusiveDay(e).isAfter(dayOnly(e.start));

  /// Colonnes d’un événement journée sur une plage de jours.
  static ({int startCol, int endCol})? allDayRangeSpan(
    CalendarEvent e,
    DateTime rangeStart,
    int dayCount,
  ) {
    if (!e.allDay || dayCount <= 0) return null;
    final start0 = dayOnly(rangeStart);
    final end0 = start0.add(Duration(days: dayCount - 1));
    final start = dayOnly(e.start);
    final last = lastInclusiveDay(e);
    if (last.isBefore(start0) || start.isAfter(end0)) return null;
    final startCol =
        start.isBefore(start0) ? 0 : start.difference(start0).inDays;
    final endCol =
        last.isAfter(end0) ? dayCount - 1 : last.difference(start0).inDays;
    return (startCol: startCol, endCol: endCol);
  }

  /// Colonnes 0–6 d’un événement journée sur la semaine affichée.
  static ({int startCol, int endCol})? allDayWeekSpan(
    CalendarEvent e,
    DateTime weekStart,
  ) =>
      allDayRangeSpan(e, weekStart, 7);

  /// Place les barres journée sur des lignes sans chevauchement.
  static List<({CalendarEvent event, int startCol, int endCol, int lane})>
      packAllDayRange(
    List<CalendarEvent> events,
    DateTime rangeStart,
    int dayCount,
  ) {
    final spans = <({CalendarEvent event, int startCol, int endCol})>[];
    for (final e in events) {
      final span = allDayRangeSpan(e, rangeStart, dayCount);
      if (span == null) continue;
      spans.add((event: e, startCol: span.startCol, endCol: span.endCol));
    }
    spans.sort((a, b) {
      final byStart = a.startCol.compareTo(b.startCol);
      if (byStart != 0) return byStart;
      final aLen = a.endCol - a.startCol;
      final bLen = b.endCol - b.startCol;
      return bLen.compareTo(aLen);
    });
    final laneEnds = <int>[];
    final out = <({CalendarEvent event, int startCol, int endCol, int lane})>[];
    for (final s in spans) {
      var lane = 0;
      while (lane < laneEnds.length && laneEnds[lane] >= s.startCol) {
        lane++;
      }
      if (lane == laneEnds.length) {
        laneEnds.add(s.endCol);
      } else {
        laneEnds[lane] = s.endCol;
      }
      out.add((
        event: s.event,
        startCol: s.startCol,
        endCol: s.endCol,
        lane: lane,
      ));
    }
    return out;
  }

  static List<({CalendarEvent event, int startCol, int endCol, int lane})>
      packAllDayWeek(List<CalendarEvent> events, DateTime weekStart) =>
          packAllDayRange(events, weekStart, 7);

  static CalendarEvent? nextEvent(List<CalendarEvent> events, DateTime now) {
    CalendarEvent? best;
    for (final e in upcomingEvents(events, now)) {
      if (best == null || e.start.isBefore(best.start)) best = e;
    }
    return best;
  }

  /// Événements encore pertinents (à venir / en cours).
  /// Les occurrences passées de la semaine ne polluent pas l’accueil.
  static List<CalendarEvent> upcomingEvents(
    List<CalendarEvent> events,
    DateTime now,
  ) {
    final grace = now.subtract(const Duration(minutes: 5));
    final today = DateTime(now.year, now.month, now.day);
    final list = events.where((e) {
      if (e.allDay) {
        return !lastInclusiveDay(e).isBefore(today);
      }
      // En cours jusqu’à DTEND, sinon ~2 h après le début.
      final end = e.end ?? e.start.add(const Duration(hours: 2));
      return !end.isBefore(grace);
    }).toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    return dedupeIdentical(list);
  }

  /// Jour + date + heure (veille / détail) — jamais « dans X j ».
  static String scheduleLabel(CalendarEvent event) {
    final day = _capitalize(
      DateFormat('EEEE d MMM', 'fr_FR').format(event.start),
    );
    if (event.allDay) {
      if (isMultiDay(event)) {
        final last = lastInclusiveDay(event);
        final endDay = _capitalize(
          DateFormat('EEEE d MMM', 'fr_FR').format(last),
        );
        return '$day → $endDay · journée';
      }
      return '$day · journée';
    }
    final time = DateFormat('HH:mm').format(event.start);
    final end = event.end;
    if (end != null && !end.isAtSameMomentAs(event.start) && !event.allDay) {
      final endT = DateFormat('HH:mm').format(end);
      return '$day · $time–$endT';
    }
    return '$day · $time';
  }

  static String _capitalize(String s) {
    final t = s.trim();
    if (t.isEmpty) return t;
    return '${t[0].toUpperCase()}${t.substring(1)}';
  }

  /// "dans 12 min", "dans 2 h", "demain 09:00", etc.
  static String countdownLabel(CalendarEvent event, DateTime now) {
    final diff = event.start.difference(now);
    if (diff.inMinutes < 1) return 'maintenant';
    if (diff.inMinutes < 60) return 'dans ${diff.inMinutes} min';
    if (diff.inHours < 24 && event.start.day == now.day) {
      final h = diff.inHours;
      final m = diff.inMinutes % 60;
      if (m == 0) return 'dans ${h}h';
      return 'dans ${h}h ${m.toString().padLeft(2, '0')}';
    }
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final day = DateTime(event.start.year, event.start.month, event.start.day);
    if (day == tomorrow) {
      final t =
          '${event.start.hour.toString().padLeft(2, '0')}:${event.start.minute.toString().padLeft(2, '0')}';
      return event.allDay ? 'demain' : 'demain $t';
    }
    return 'dans ${diff.inDays} j';
  }

  static bool isSoon(CalendarEvent event, DateTime now,
      {int withinMinutes = 15}) {
    final diff = event.start.difference(now);
    return !diff.isNegative && diff.inMinutes <= withinMinutes;
  }
}
