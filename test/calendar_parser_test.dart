import 'package:flutter_test/flutter_test.dart';

import 'package:salon/models.dart';
import 'package:salon/services/agenda_helpers.dart';
import 'package:salon/services/calendar_service.dart';

void main() {
  test('parse les events ICS Google', () {
    const ics = '''
BEGIN:VCALENDAR
BEGIN:VEVENT
DTSTART:20260917T090000
SUMMARY:Stand-up
END:VEVENT
BEGIN:VEVENT
DTSTART;VALUE=DATE:20260918
SUMMARY:Jour férié
END:VEVENT
END:VCALENDAR
''';
    final now = DateTime(2026, 9, 17, 8);
    final events = CalendarService.parseIcs(ics, now);
    expect(events, isNotEmpty);
    expect(events.first.title, 'Stand-up');
    expect(events.any((e) => e.allDay && e.title == 'Jour férié'), isTrue);
  });

  test('expand RRULE WEEKLY BYDAY', () {
    const ics = '''
BEGIN:VCALENDAR
BEGIN:VEVENT
DTSTART:20260914T180000
RRULE:FREQ=WEEKLY;BYDAY=MO,WE
SUMMARY:Cours
END:VEVENT
END:VCALENDAR
''';
    // 14 Sep 2026 = Monday
    final now = DateTime(2026, 9, 14, 8);
    final events = CalendarService.parseIcs(ics, now);
    final titles = events.where((e) => e.title == 'Cours').toList();
    expect(titles.length, greaterThanOrEqualTo(2));
    expect(
      titles.map((e) => e.start.weekday).toSet(),
      containsAll([DateTime.monday, DateTime.wednesday]),
    );
  });

  test('parse un séjour all-day sur plusieurs jours (DTEND exclusif)', () {
    const ics = '''
BEGIN:VCALENDAR
BEGIN:VEVENT
DTSTART;VALUE=DATE:20261226
DTEND;VALUE=DATE:20261230
SUMMARY:Chalet Chippis
END:VEVENT
END:VCALENDAR
''';
    final now = DateTime(2026, 12, 23, 11);
    final events = CalendarService.parseIcs(ics, now);
    expect(events, hasLength(1));
    final e = events.single;
    expect(e.title, 'Chalet Chippis');
    expect(e.allDay, isTrue);
    expect(e.start, DateTime(2026, 12, 26));
    expect(e.end, DateTime(2026, 12, 30));
    expect(AgendaHelpers.occursOn(e, DateTime(2026, 12, 25)), isFalse);
    expect(AgendaHelpers.occursOn(e, DateTime(2026, 12, 26)), isTrue);
    expect(AgendaHelpers.occursOn(e, DateTime(2026, 12, 27)), isTrue);
    expect(AgendaHelpers.occursOn(e, DateTime(2026, 12, 28)), isTrue);
    expect(AgendaHelpers.occursOn(e, DateTime(2026, 12, 29)), isTrue);
    expect(AgendaHelpers.occursOn(e, DateTime(2026, 12, 30)), isFalse);
  });

  test('un séjour en cours reste dans les prochains événements', () {
    final e = CalendarEvent(
      start: DateTime(2026, 12, 26),
      end: DateTime(2026, 12, 30),
      title: 'Chalet Chippis',
      allDay: true,
    );
    final upcoming = AgendaHelpers.upcomingEvents(
      [e],
      DateTime(2026, 12, 27, 18),
    );
    expect(upcoming, hasLength(1));
    expect(AgendaHelpers.nextEvent([e], DateTime(2026, 12, 27, 18))?.title,
        'Chalet Chippis');
  });

  test('le plafond garde décembre même avec plus de 400 événements de l’année', () {
    final now = DateTime(2026, 12, 23, 12);
    final events = <CalendarEvent>[
      for (var i = 0; i < 450; i++)
        CalendarEvent(
          start: DateTime(2026, 1, 2).add(Duration(days: i % 300, hours: 9)),
          title: 'Ancien $i',
          calendarName: i.isEven ? 'Agenda Team Papa' : 'Agenda Team Maman',
        ),
      CalendarEvent(
        start: DateTime(2026, 12, 26),
        end: DateTime(2026, 12, 30),
        title: 'Chalet Chippis',
        allDay: true,
        calendarName: 'Agenda Team Papa',
      ),
      CalendarEvent(
        start: DateTime(2026, 12, 23, 18),
        title: 'Ce soir',
        calendarName: 'Agenda Team Maman',
      ),
    ];
    final kept = CalendarService.capEvents(events, now: now);
    expect(kept.length, events.length);
    expect(kept.any((e) => e.title == 'Chalet Chippis'), isTrue);
    expect(kept.any((e) => e.title == 'Ce soir'), isTrue);
    expect(
      kept.map((e) => e.calendarName).toSet(),
      containsAll(['Agenda Team Papa', 'Agenda Team Maman']),
    );
  });

  test('si le plafond est dépassé, les événements en cours restent', () {
    final now = DateTime(2026, 12, 23, 12);
    final events = <CalendarEvent>[
      for (var i = 0; i < 50; i++)
        CalendarEvent(
          start: DateTime(2026, 1, 2).add(Duration(days: i)),
          title: 'Passé $i',
        ),
      CalendarEvent(
        start: DateTime(2026, 12, 23, 18),
        title: 'Maintenant',
      ),
    ];
    final kept = CalendarService.capEvents(events, now: now, max: 10);
    expect(kept, hasLength(10));
    expect(kept.any((e) => e.title == 'Maintenant'), isTrue);
    expect(kept.first.title, 'Passé 41');
  });

  test('un séjour journée forme une barre continue sur la semaine', () {
    final e = CalendarEvent(
      start: DateTime(2026, 12, 23),
      end: DateTime(2026, 12, 28),
      title: 'Vacances scolaires',
      allDay: true,
    );
    final weekStart = DateTime(2026, 12, 21);
    final packed = AgendaHelpers.packAllDayWeek([e], weekStart);
    expect(packed, hasLength(1));
    expect(packed.single.startCol, 2); // mercredi
    expect(packed.single.endCol, 6); // dimanche
    expect(packed.single.lane, 0);
  });
}
