import '../models.dart';

/// Helpers agenda / countdown.
class AgendaHelpers {
  /// Nom d'agenda tel que saisi dans le portail (jamais la mention technique).
  static String calendarName(CalendarEvent e) {
    final n = e.calendarName.trim();
    return n.isEmpty ? 'Agenda' : n;
  }

  static CalendarEvent? nextEvent(List<CalendarEvent> events, DateTime now) {
    CalendarEvent? best;
    for (final e in events) {
      if (e.start.isBefore(now.subtract(const Duration(minutes: 1)))) continue;
      if (best == null || e.start.isBefore(best.start)) best = e;
    }
    return best;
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
