import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import '../services/agenda_helpers.dart';
import '../theme.dart';
import 'chrome.dart';

enum _AgendaMode { week, upcoming }

/// Pastille match (LS / Fribourg) sur un jour — pas un événement agenda.
class AgendaSportMarker {
  const AgendaSportMarker({
    required this.date,
    required this.label,
    required this.time,
    required this.hockey,
  });

  final DateTime date;
  final String label;
  final String time;
  final bool hockey;
}

/// Agenda : semaine courante (défaut) ou liste des prochains.
class AgendaPage extends StatefulWidget {
  const AgendaPage({
    super.key,
    required this.events,
    required this.now,
    this.usingDemo = false,
    this.errors = const [],
    this.onRefresh,
    this.sportMarkers = const [],
  });

  final List<CalendarEvent> events;
  final DateTime now;
  final bool usingDemo;
  final List<String> errors;
  final VoidCallback? onRefresh;
  final List<AgendaSportMarker> sportMarkers;

  @override
  State<AgendaPage> createState() => _AgendaPageState();
}

class _AgendaPageState extends State<AgendaPage> {
  _AgendaMode _mode = _AgendaMode.week;
  String? _calendarFilter;
  late DateTime _now;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _now = widget.now;
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _now = DateTime.now());
    });
  }

  @override
  void didUpdateWidget(covariant AgendaPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.now != widget.now) {
      _now = widget.now;
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  List<String> get _calendars {
    final set = <String>{};
    for (final e in widget.events) {
      set.add(AgendaHelpers.calendarName(e));
    }
    final list = set.toList()..sort();
    return list;
  }

  List<CalendarEvent> get _filtered {
    if (_calendarFilter == null) return widget.events;
    return widget.events
        .where((e) => AgendaHelpers.calendarName(e) == _calendarFilter)
        .toList();
  }

  DateTime get _weekStart {
    final d = DateTime(_now.year, _now.month, _now.day);
    return d.subtract(Duration(days: (_now.weekday + 6) % 7));
  }

  List<DateTime> get _weekDays =>
      List.generate(7, (i) => _weekStart.add(Duration(days: i)));

  List<CalendarEvent> _eventsOn(DateTime day) {
    final d = DateTime(day.year, day.month, day.day);
    return _filtered.where((e) {
      final s = DateTime(e.start.year, e.start.month, e.start.day);
      return s == d;
    }).toList()
      ..sort((a, b) {
        if (a.allDay != b.allDay) return a.allDay ? -1 : 1;
        return a.start.compareTo(b.start);
      });
  }

  List<AgendaSportMarker> _markersOn(DateTime day) {
    final d = DateTime(day.year, day.month, day.day);
    return widget.sportMarkers.where((m) {
      final s = DateTime(m.date.year, m.date.month, m.date.day);
      return s == d;
    }).toList();
  }

  /// Prochains = à venir + en cours ; la semaine garde aussi le passé.
  List<CalendarEvent> get _upcoming =>
      AgendaHelpers.upcomingEvents(_filtered, _now);

  static const _palette = <Color>[
    SalonTheme.accent,
    Color(0xFF7EB6FF),
    Color(0xFF8FD694),
    Color(0xFFE8B86D),
    Color(0xFFD99BE0),
    Color(0xFF7AD6D0),
  ];

  Color _calendarColor(String name) {
    var h = 0;
    for (final c in name.toLowerCase().codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return _palette[h % _palette.length];
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime(_now.year, _now.month, _now.day);
    final weekLabel =
        'Semaine du ${DateFormat('d MMM', 'fr_FR').format(_weekStart)}';

    return GlassCard(
      glow: true,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'Agenda',
                style: TextStyle(
                  fontFamily: SalonTheme.displayFont,
                  fontSize: 24,
                  fontWeight: FontWeight.w300,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 14),
              _ModeChip(
                label: 'Semaine',
                selected: _mode == _AgendaMode.week,
                onTap: () => setState(() => _mode = _AgendaMode.week),
              ),
              const SizedBox(width: 8),
              _ModeChip(
                label: 'Prochains',
                selected: _mode == _AgendaMode.upcoming,
                onTap: () => setState(() => _mode = _AgendaMode.upcoming),
              ),
              const Spacer(),
              if (_mode == _AgendaMode.week)
                Text(
                  weekLabel,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.55),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              if (widget.usingDemo)
                const Padding(
                  padding: EdgeInsets.only(left: 10),
                  child: Text(
                    'Mode démo',
                    style: TextStyle(color: SalonTheme.muted, fontSize: 12),
                  ),
                ),
              if (widget.onRefresh != null)
                IconButton(
                  onPressed: widget.onRefresh,
                  icon: const Icon(Icons.refresh_rounded, size: 20),
                  color: SalonTheme.muted,
                ),
            ],
          ),
          if (widget.errors.isNotEmpty) ...[
            const SizedBox(height: 8),
            ...widget.errors.take(4).map(
              (msg) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: SalonTheme.surfaceDanger,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: SalonTheme.danger.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.event_busy_rounded,
                        color: SalonTheme.danger,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          msg,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: SalonTheme.danger,
                            fontSize: 13,
                            height: 1.3,
                            fontFamily: SalonTheme.uiFont,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _Chip(
                  label: 'Tous',
                  selected: _calendarFilter == null,
                  color: SalonTheme.accent,
                  onTap: () => setState(() => _calendarFilter = null),
                ),
                for (final c in _calendars) ...[
                  const SizedBox(width: 8),
                  _Chip(
                    label: c,
                    selected: _calendarFilter == c,
                    color: _calendarColor(c),
                    onTap: () => setState(() => _calendarFilter = c),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: _mode == _AgendaMode.week
                ? _WeekView(
                    days: _weekDays,
                    today: today,
                    now: _now,
                    eventsOn: _eventsOn,
                    markersOn: _markersOn,
                    colorOf: _calendarColor,
                    onEventTap: _showEvent,
                  )
                : _UpcomingList(
                    events: _upcoming,
                    now: _now,
                    colorOf: _calendarColor,
                    onEventTap: _showEvent,
                  ),
          ),
        ],
      ),
    );
  }

  void _showEvent(CalendarEvent e) {
    final when = e.allDay
        ? DateFormat('EEEE d MMMM', 'fr_FR').format(e.start)
        : DateFormat('EEEE d MMMM · HH:mm', 'fr_FR').format(e.start);
    final past = e.start.isBefore(_now);
    final countdown = past
        ? 'passé'
        : AgendaHelpers.countdownLabel(e, _now);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF151922),
        title: Text(e.title, style: const TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(when, style: const TextStyle(color: SalonTheme.muted)),
            if (countdown.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                countdown,
                style: TextStyle(
                  color: past ? SalonTheme.muted : const Color(0xFFB3D0FF),
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              'Agenda : ${AgendaHelpers.calendarName(e)}',
              style: const TextStyle(color: SalonTheme.sand),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}

class _WeekView extends StatelessWidget {
  const _WeekView({
    required this.days,
    required this.today,
    required this.now,
    required this.eventsOn,
    required this.markersOn,
    required this.colorOf,
    required this.onEventTap,
  });

  final List<DateTime> days;
  final DateTime today;
  final DateTime now;
  final List<CalendarEvent> Function(DateTime) eventsOn;
  final List<AgendaSportMarker> Function(DateTime) markersOn;
  final Color Function(String) colorOf;
  final ValueChanged<CalendarEvent> onEventTap;

  @override
  Widget build(BuildContext context) {
    const labels = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < 7; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: _WeekDayColumn(
              label: labels[i],
              day: days[i],
              isToday: days[i] == today,
              now: now,
              events: eventsOn(days[i]),
              markers: markersOn(days[i]),
              colorOf: colorOf,
              onEventTap: onEventTap,
            ),
          ),
        ],
      ],
    );
  }
}

class _WeekDayColumn extends StatelessWidget {
  const _WeekDayColumn({
    required this.label,
    required this.day,
    required this.isToday,
    required this.now,
    required this.events,
    required this.markers,
    required this.colorOf,
    required this.onEventTap,
  });

  final String label;
  final DateTime day;
  final bool isToday;
  final DateTime now;
  final List<CalendarEvent> events;
  final List<AgendaSportMarker> markers;
  final Color Function(String) colorOf;
  final ValueChanged<CalendarEvent> onEventTap;

  @override
  Widget build(BuildContext context) {
    final empty = events.isEmpty && markers.isEmpty;
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: isToday ? 0.08 : 0.035),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isToday
              ? SalonTheme.accent.withValues(alpha: 0.55)
              : Colors.white.withValues(alpha: 0.07),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.45),
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 4),
          Center(
            child: Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: isToday
                  ? const BoxDecoration(
                      color: SalonTheme.accent,
                      shape: BoxShape.circle,
                    )
                  : null,
              child: Text(
                '${day.day}',
                style: TextStyle(
                  color: isToday
                      ? Colors.white
                      : Colors.white.withValues(alpha: 0.88),
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: empty
                ? Center(
                    child: Text(
                      '—',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.2),
                        fontSize: 16,
                      ),
                    ),
                  )
                : ListView(
                    padding: EdgeInsets.zero,
                    children: [
                      for (final m in markers) ...[
                        _SportMarkerTile(marker: m),
                        const SizedBox(height: 5),
                      ],
                      for (var i = 0; i < events.length; i++) ...[
                        if (i > 0) const SizedBox(height: 5),
                        Builder(
                          builder: (context) {
                            final e = events[i];
                            final past = !e.allDay &&
                                e.start.isBefore(now.subtract(
                                  const Duration(minutes: 1),
                                ));
                            final pastAllDay = e.allDay &&
                                DateTime(
                                  e.start.year,
                                  e.start.month,
                                  e.start.day,
                                ).isBefore(
                                  DateTime(now.year, now.month, now.day),
                                );
                            return _EventTile(
                              event: e,
                              color: colorOf(AgendaHelpers.calendarName(e)),
                              past: past || pastAllDay,
                              onTap: () => onEventTap(e),
                            );
                          },
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _SportMarkerTile extends StatelessWidget {
  const _SportMarkerTile({required this.marker});

  final AgendaSportMarker marker;

  @override
  Widget build(BuildContext context) {
    final color = marker.hockey
        ? const Color(0xFF7AD6D0)
        : const Color(0xFF7EB6FF);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Row(
        children: [
          Icon(
            marker.hockey ? Icons.sports_hockey : Icons.sports_soccer_rounded,
            size: 12,
            color: color,
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  marker.time,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  marker.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.92),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    height: 1.15,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _UpcomingList extends StatelessWidget {
  const _UpcomingList({
    required this.events,
    required this.now,
    required this.colorOf,
    required this.onEventTap,
  });

  final List<CalendarEvent> events;
  final DateTime now;
  final Color Function(String) colorOf;
  final ValueChanged<CalendarEvent> onEventTap;

  @override
  Widget build(BuildContext context) {
    if (events.isEmpty) {
      return Center(
        child: Text(
          'Aucun prochain événement',
          style: TextStyle(color: Colors.white.withValues(alpha: 0.45)),
        ),
      );
    }
    return ListView.separated(
      itemCount: events.length.clamp(0, 40),
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        final e = events[i];
        final dayLabel = DateFormat('EEEE d MMMM', 'fr_FR').format(e.start);
        final time = e.allDay ? 'Journée' : DateFormat('HH:mm').format(e.start);
        final past = e.start.isBefore(now);
        return Material(
          color: Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: () => onEventTap(e),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 36,
                    decoration: BoxDecoration(
                      color: colorOf(AgendaHelpers.calendarName(e)),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          e.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(
                              alpha: past ? 0.55 : 0.95,
                            ),
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$dayLabel · $time'
                          '${past ? '' : ' · ${AgendaHelpers.countdownLabel(e, now)}'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.45),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    AgendaHelpers.calendarName(e),
                    style: TextStyle(
                      color: colorOf(AgendaHelpers.calendarName(e)),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _EventTile extends StatelessWidget {
  const _EventTile({
    required this.event,
    required this.color,
    required this.past,
    required this.onTap,
  });

  final CalendarEvent event;
  final Color color;
  final bool past;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final time = event.allDay ? 'Jour' : DateFormat('H:mm').format(event.start);
    return Material(
      color: color.withValues(alpha: past ? 0.22 : 0.75),
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                time,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: past ? 0.55 : 0.9),
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                event.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: past ? 0.55 : 0.95),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  height: 1.15,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModeChip extends StatelessWidget {
  const _ModeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? SalonTheme.accent.withValues(alpha: 0.9)
          : Colors.white.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : Colors.white70,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? color.withValues(alpha: 0.9)
          : Colors.white.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : Colors.white70,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ),
      ),
    );
  }
}
