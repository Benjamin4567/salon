import 'package:flutter_test/flutter_test.dart';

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
}
