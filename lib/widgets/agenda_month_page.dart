import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import '../services/agenda_helpers.dart';
import '../theme.dart';
import 'chrome.dart';
import 'event_detail_sheet.dart';

enum _AgendaMode { day, week, month, year, upcoming }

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
    this.onOpenSports,
    this.calendarNames = const [],
    this.homeLat = 46.6921,
    this.homeLon = 6.7085,
    this.homeLabel = 'Bercher',
  });

  final List<CalendarEvent> events;
  final DateTime now;
  final bool usingDemo;
  final List<String> errors;
  final VoidCallback? onRefresh;
  final List<AgendaSportMarker> sportMarkers;
  final VoidCallback? onOpenSports;
  final List<String> calendarNames;
  final double homeLat;
  final double homeLon;
  final String homeLabel;

  @override
  State<AgendaPage> createState() => _AgendaPageState();
}

class _AgendaPageState extends State<AgendaPage> {
  _AgendaMode _mode = _AgendaMode.week;
  String? _calendarFilter;
  late DateTime _now;
  late DateTime _cursor;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _now = widget.now;
    _cursor = DateTime(_now.year, _now.month, _now.day);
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
    final set = <String>{
      for (final name in widget.calendarNames)
        if (name.trim().isNotEmpty) name.trim(),
    };
    for (final e in widget.events) {
      set.addAll(AgendaHelpers.calendarNames(e));
    }
    final list = set.toList()..sort();
    return list;
  }

  List<CalendarEvent> get _filtered {
    final base = AgendaHelpers.dedupeIdentical(widget.events);
    if (_calendarFilter == null) return base;
    return base
        .where((e) => AgendaHelpers.belongsToCalendar(e, _calendarFilter!))
        .toList();
  }

  DateTime get _cursorDay => DateTime(_cursor.year, _cursor.month, _cursor.day);

  DateTime get _weekStart {
    final d = _cursorDay;
    return d.subtract(Duration(days: (d.weekday + 6) % 7));
  }

  List<DateTime> get _weekDays =>
      List.generate(7, (i) => _weekStart.add(Duration(days: i)));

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
    final periodLabel = switch (_mode) {
      _AgendaMode.day =>
        DateFormat('EEEE d MMMM y', 'fr_FR').format(_cursorDay),
      _AgendaMode.week =>
        'Semaine du ${DateFormat('d MMM', 'fr_FR').format(_weekStart)}',
      _AgendaMode.month => DateFormat('MMMM y', 'fr_FR').format(_cursorDay),
      _AgendaMode.year => '${_cursor.year}',
      _AgendaMode.upcoming => '',
    };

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
                label: 'Jour',
                selected: _mode == _AgendaMode.day,
                onTap: () => setState(() => _mode = _AgendaMode.day),
              ),
              const SizedBox(width: 8),
              _ModeChip(
                label: 'Semaine',
                selected: _mode == _AgendaMode.week,
                onTap: () => setState(() => _mode = _AgendaMode.week),
              ),
              const SizedBox(width: 8),
              _ModeChip(
                label: 'Mois',
                selected: _mode == _AgendaMode.month,
                onTap: () => setState(() => _mode = _AgendaMode.month),
              ),
              const SizedBox(width: 8),
              _ModeChip(
                label: 'Année',
                selected: _mode == _AgendaMode.year,
                onTap: () => setState(() => _mode = _AgendaMode.year),
              ),
              const SizedBox(width: 8),
              _ModeChip(
                label: 'Prochains',
                selected: _mode == _AgendaMode.upcoming,
                onTap: () => setState(() => _mode = _AgendaMode.upcoming),
              ),
              const Spacer(),
              if (_mode != _AgendaMode.upcoming) ...[
                IconButton(
                  onPressed: _shiftPeriod(-1),
                  icon: const Icon(Icons.chevron_left_rounded, size: 22),
                  color: SalonTheme.muted,
                  visualDensity: VisualDensity.compact,
                ),
                Text(
                  periodLabel,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.7),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                IconButton(
                  onPressed: _shiftPeriod(1),
                  icon: const Icon(Icons.chevron_right_rounded, size: 22),
                  color: SalonTheme.muted,
                  visualDensity: VisualDensity.compact,
                ),
                TextButton(
                  onPressed: () => setState(() {
                    _cursor = DateTime(_now.year, _now.month, _now.day);
                  }),
                  child: const Text('Aujourd’hui'),
                ),
              ],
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
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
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
            child: switch (_mode) {
              _AgendaMode.day => _WeekView(
                  days: [_cursorDay],
                  today: today,
                  now: _now,
                  events: _filtered,
                  markers: widget.sportMarkers,
                  colorOf: _calendarColor,
                  onEventTap: _showEvent,
                  onMatchTap: widget.onOpenSports,
                ),
              _AgendaMode.week => _WeekView(
                  days: _weekDays,
                  today: today,
                  now: _now,
                  events: _filtered,
                  markers: widget.sportMarkers,
                  colorOf: _calendarColor,
                  onEventTap: _showEvent,
                  onMatchTap: widget.onOpenSports,
                ),
              _AgendaMode.month => _MonthView(
                  month: DateTime(_cursor.year, _cursor.month, 1),
                  today: today,
                  events: _filtered,
                  markers: widget.sportMarkers,
                  colorOf: _calendarColor,
                  onEventTap: _showEvent,
                  onMatchTap: widget.onOpenSports,
                  onDayTap: (d) => setState(() {
                    _cursor = d;
                    _mode = _AgendaMode.day;
                  }),
                ),
              _AgendaMode.year => _YearView(
                  year: _cursor.year,
                  today: today,
                  events: _filtered,
                  onMonthTap: (m) => setState(() {
                    _cursor = DateTime(_cursor.year, m, 1);
                    _mode = _AgendaMode.month;
                  }),
                ),
              _AgendaMode.upcoming => _UpcomingList(
                  events: _upcoming,
                  now: _now,
                  colorOf: _calendarColor,
                  onEventTap: _showEvent,
                ),
            },
          ),
        ],
      ),
    );
  }

  VoidCallback _shiftPeriod(int dir) {
    return () => setState(() {
          _cursor = switch (_mode) {
            _AgendaMode.day => _cursorDay.add(Duration(days: dir)),
            _AgendaMode.week => _cursorDay.add(Duration(days: 7 * dir)),
            _AgendaMode.month => DateTime(_cursor.year, _cursor.month + dir, 1),
            _AgendaMode.year => DateTime(_cursor.year + dir, _cursor.month, 1),
            _AgendaMode.upcoming => _cursorDay,
          };
        });
  }

  void _showEvent(CalendarEvent e) {
    unawaited(
      showEventDetailSheet(
        context,
        event: e,
        homeLat: widget.homeLat,
        homeLon: widget.homeLon,
        homeLabel: widget.homeLabel,
      ),
    );
  }
}

class _WeekView extends StatefulWidget {
  const _WeekView({
    required this.days,
    required this.today,
    required this.now,
    required this.events,
    required this.markers,
    required this.colorOf,
    required this.onEventTap,
    this.onMatchTap,
  });

  final List<DateTime> days;
  final DateTime today;
  final DateTime now;
  final List<CalendarEvent> events;
  final List<AgendaSportMarker> markers;
  final Color Function(String) colorOf;
  final ValueChanged<CalendarEvent> onEventTap;
  final VoidCallback? onMatchTap;

  @override
  State<_WeekView> createState() => _WeekViewState();
}

class _WeekViewState extends State<_WeekView> {
  static const _gutter = 42.0;
  static const _hourH = 44.0;
  static const _laneH = 20.0;
  static const _headerH = 52.0;
  static const _labels = [
    'LUN.',
    'MAR.',
    'MER.',
    'JEU.',
    'VEN.',
    'SAM.',
    'DIM.'
  ];

  String _labelFor(DateTime day) => _labels[(day.weekday + 6) % 7];

  final _scroll = ScrollController();
  bool _didJump = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  List<CalendarEvent> get _timed =>
      widget.events.where((e) => !e.allDay).toList();

  (int, int) get _hourRange {
    var startH = 8;
    var endH = 21;
    for (final e in _timed) {
      startH = startH < e.start.hour ? startH : e.start.hour;
      final end = e.end ?? e.start.add(const Duration(hours: 1));
      final eh = end.minute > 0 || end.second > 0 ? end.hour + 1 : end.hour;
      if (eh > endH) endH = eh;
    }
    for (final m in widget.markers) {
      final parsed = _parseHm(m.time);
      if (parsed != null) {
        if (parsed.$1 < startH) startH = parsed.$1;
        if (parsed.$1 + 2 > endH) endH = parsed.$1 + 2;
      }
    }
    if (widget.days.any((d) => d == widget.today)) {
      if (widget.now.hour < startH) startH = widget.now.hour;
      if (widget.now.hour + 1 > endH) endH = widget.now.hour + 1;
    }
    startH = startH.clamp(0, 22);
    endH = endH.clamp(startH + 1, 24);
    return (startH, endH);
  }

  (int, int)? _parseHm(String raw) {
    final m = RegExp(r'(\d{1,2})[:hH](\d{2})?').firstMatch(raw.trim());
    if (m == null) return null;
    final h = int.tryParse(m.group(1)!);
    final min = int.tryParse(m.group(2) ?? '0') ?? 0;
    if (h == null) return null;
    return (h, min);
  }

  void _jumpToNow(int startH) {
    if (_didJump || !_scroll.hasClients) return;
    _didJump = true;
    final minutes = widget.now.hour * 60 + widget.now.minute - startH * 60;
    final target = (minutes / 60.0) * _hourH - 48;
    _scroll.jumpTo(target.clamp(0.0, _scroll.position.maxScrollExtent));
  }

  @override
  Widget build(BuildContext context) {
    final hours = _hourRange;
    final startH = hours.$1;
    final endH = hours.$2;
    final hourCount = endH - startH;
    final packed = AgendaHelpers.packAllDayRange(
      widget.events,
      widget.days.first,
      widget.days.length,
    );
    final lanes = packed.isEmpty
        ? 0
        : packed.map((s) => s.lane).reduce((a, b) => a > b ? a : b) + 1;
    final allDayH = lanes == 0 ? 8.0 : (lanes * (_laneH + 3) + 8);

    WidgetsBinding.instance.addPostFrameCallback((_) => _jumpToNow(startH));

    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Column(
          children: [
            SizedBox(
              height: _headerH,
              child: Row(
                children: [
                  const SizedBox(width: _gutter),
                  for (var i = 0; i < widget.days.length; i++)
                    Expanded(
                      child: _DayHeader(
                        label: _labelFor(widget.days[i]),
                        day: widget.days[i],
                        isToday: widget.days[i] == widget.today,
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(
              height: allDayH,
              child: _AllDayBand(
                gutter: _gutter,
                laneH: _laneH,
                days: widget.days,
                today: widget.today,
                spans: packed,
                colorOf: widget.colorOf,
                onEventTap: widget.onEventTap,
              ),
            ),
            Divider(
              height: 1,
              thickness: 1,
              color: Colors.white.withValues(alpha: 0.08),
            ),
            Expanded(
              child: SingleChildScrollView(
                controller: _scroll,
                child: SizedBox(
                  height: hourCount * _hourH,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: _gutter,
                        child: _HourGutter(
                          startH: startH,
                          endH: endH,
                          hourH: _hourH,
                        ),
                      ),
                      for (var i = 0; i < widget.days.length; i++)
                        Expanded(
                          child: _DayTimeColumn(
                            day: widget.days[i],
                            today: widget.today,
                            now: widget.now,
                            startH: startH,
                            endH: endH,
                            hourH: _hourH,
                            events: _timed,
                            markers: widget.markers,
                            colorOf: widget.colorOf,
                            onEventTap: widget.onEventTap,
                            onMatchTap: widget.onMatchTap,
                            parseHm: _parseHm,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({
    required this.label,
    required this.day,
    required this.isToday,
  });

  final String label;
  final DateTime day;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          label,
          style: TextStyle(
            color: isToday
                ? SalonTheme.accent
                : Colors.white.withValues(alpha: 0.45),
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 3),
        Container(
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
              color:
                  isToday ? Colors.white : Colors.white.withValues(alpha: 0.88),
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _AllDayBand extends StatelessWidget {
  const _AllDayBand({
    required this.gutter,
    required this.laneH,
    required this.days,
    required this.today,
    required this.spans,
    required this.colorOf,
    required this.onEventTap,
  });

  final double gutter;
  final double laneH;
  final List<DateTime> days;
  final DateTime today;
  final List<({CalendarEvent event, int startCol, int endCol, int lane})> spans;
  final Color Function(String) colorOf;
  final ValueChanged<CalendarEvent> onEventTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: gutter,
          child: spans.isEmpty
              ? const SizedBox.shrink()
              : Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'JOURNÉE',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.4),
                        fontSize: 8,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ),
                ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, c) {
              final colW = c.maxWidth / days.length;
              return Stack(
                children: [
                  Row(
                    children: [
                      for (var i = 0; i < days.length; i++)
                        Expanded(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: days[i] == today
                                  ? SalonTheme.accent.withValues(alpha: 0.08)
                                  : Colors.transparent,
                              border: Border(
                                left: BorderSide(
                                  color: i == 0
                                      ? Colors.transparent
                                      : Colors.white.withValues(alpha: 0.08),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  for (final s in spans)
                    Positioned(
                      left: s.startCol * colW + 2,
                      width: (s.endCol - s.startCol + 1) * colW - 4,
                      top: 4 + s.lane * (laneH + 3),
                      height: laneH,
                      child: _AllDayBar(
                        event: s.event,
                        color: colorOf(AgendaHelpers.calendarName(s.event)),
                        continuesLeft: AgendaHelpers.dayOnly(s.event.start)
                            .isBefore(days.first),
                        continuesRight: AgendaHelpers.lastInclusiveDay(s.event)
                            .isAfter(days.last),
                        onTap: () => onEventTap(s.event),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _AllDayBar extends StatelessWidget {
  const _AllDayBar({
    required this.event,
    required this.color,
    required this.continuesLeft,
    required this.continuesRight,
    required this.onTap,
  });

  final CalendarEvent event;
  final Color color;
  final bool continuesLeft;
  final bool continuesRight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.horizontal(
      left: Radius.circular(continuesLeft ? 2 : 6),
      right: Radius.circular(continuesRight ? 2 : 6),
    );
    return Material(
      color: color,
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              event.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                height: 1.1,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HourGutter extends StatelessWidget {
  const _HourGutter({
    required this.startH,
    required this.endH,
    required this.hourH,
  });

  final int startH;
  final int endH;
  final double hourH;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        for (var h = startH; h < endH; h++)
          Positioned(
            top: (h - startH) * hourH - 7,
            left: 0,
            right: 4,
            child: Text(
              h == 0 ? '' : '$h h',
              textAlign: TextAlign.right,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.45),
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }
}

class _TimedPlace {
  const _TimedPlace({
    required this.event,
    required this.startMin,
    required this.endMin,
    required this.col,
    required this.cols,
  });

  final CalendarEvent event;
  final int startMin;
  final int endMin;
  final int col;
  final int cols;
}

class _DayTimeColumn extends StatelessWidget {
  const _DayTimeColumn({
    required this.day,
    required this.today,
    required this.now,
    required this.startH,
    required this.endH,
    required this.hourH,
    required this.events,
    required this.markers,
    required this.colorOf,
    required this.onEventTap,
    this.onMatchTap,
    required this.parseHm,
  });

  final DateTime day;
  final DateTime today;
  final DateTime now;
  final int startH;
  final int endH;
  final double hourH;
  final List<CalendarEvent> events;
  final List<AgendaSportMarker> markers;
  final Color Function(String) colorOf;
  final ValueChanged<CalendarEvent> onEventTap;
  final VoidCallback? onMatchTap;
  final (int, int)? Function(String) parseHm;

  List<_TimedPlace> _places() {
    final day0 = DateTime(day.year, day.month, day.day);
    final day1 = day0.add(const Duration(days: 1));
    final raw = <({CalendarEvent event, int startMin, int endMin})>[];
    for (final e in events) {
      final end = e.end ?? e.start.add(const Duration(hours: 1));
      if (!end.isAfter(day0) || !e.start.isBefore(day1)) continue;
      final startMin =
          e.start.isBefore(day0) ? 0 : e.start.hour * 60 + e.start.minute;
      var endMin = end.isAfter(day1) || end.isAtSameMomentAs(day1)
          ? 24 * 60
          : end.hour * 60 + end.minute;
      if (endMin <= startMin) endMin = startMin + 30;
      raw.add((event: e, startMin: startMin, endMin: endMin));
    }
    raw.sort((a, b) => a.startMin.compareTo(b.startMin));

    final placed = <_TimedPlace>[];
    var i = 0;
    while (i < raw.length) {
      var clusterEnd = raw[i].endMin;
      var j = i + 1;
      while (j < raw.length && raw[j].startMin < clusterEnd) {
        if (raw[j].endMin > clusterEnd) clusterEnd = raw[j].endMin;
        j++;
      }
      final cluster = raw.sublist(i, j);
      final colEnds = <int>[];
      final cols = <int>[];
      for (final item in cluster) {
        var col = 0;
        while (col < colEnds.length && colEnds[col] > item.startMin) {
          col++;
        }
        if (col == colEnds.length) {
          colEnds.add(item.endMin);
        } else {
          colEnds[col] = item.endMin;
        }
        cols.add(col);
      }
      final colCount = colEnds.length;
      for (var k = 0; k < cluster.length; k++) {
        placed.add(
          _TimedPlace(
            event: cluster[k].event,
            startMin: cluster[k].startMin,
            endMin: cluster[k].endMin,
            col: cols[k],
            cols: colCount,
          ),
        );
      }
      i = j;
    }
    return placed;
  }

  @override
  Widget build(BuildContext context) {
    final isToday = day == today;
    final places = _places();
    final day0 = DateTime(day.year, day.month, day.day);
    final dayMarkers = markers.where((m) {
      final s = DateTime(m.date.year, m.date.month, m.date.day);
      return s == day0;
    }).toList();

    return LayoutBuilder(
      builder: (context, c) {
        return DecoratedBox(
          decoration: BoxDecoration(
            color: isToday
                ? SalonTheme.accent.withValues(alpha: 0.08)
                : Colors.white.withValues(alpha: 0.02),
            border: Border(
              left: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
            ),
          ),
          child: Stack(
            children: [
              for (var h = startH; h < endH; h++)
                Positioned(
                  top: (h - startH) * hourH,
                  left: 0,
                  right: 0,
                  child: Divider(
                    height: 1,
                    thickness: 1,
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
              for (final p in places)
                Positioned(
                  top: ((p.startMin - startH * 60) / 60.0) * hourH + 1,
                  height: (((p.endMin - p.startMin) / 60.0) * hourH - 2)
                      .clamp(18.0, 24 * hourH),
                  left: 2 + p.col * ((c.maxWidth - 4) / p.cols),
                  width: ((c.maxWidth - 4) / p.cols) - 2,
                  child: _TimedBlock(
                    event: p.event,
                    color: colorOf(AgendaHelpers.calendarName(p.event)),
                    onTap: () => onEventTap(p.event),
                  ),
                ),
              for (final m in dayMarkers)
                Builder(
                  builder: (context) {
                    final hm = parseHm(m.time) ?? (20, 0);
                    final top =
                        ((hm.$1 * 60 + hm.$2 - startH * 60) / 60.0) * hourH;
                    return Positioned(
                      top: top,
                      left: 2,
                      right: 2,
                      height: hourH * 1.4,
                      child: _SportBlock(
                        marker: m,
                        onTap: onMatchTap,
                      ),
                    );
                  },
                ),
              if (isToday)
                Positioned(
                  top: ((now.hour * 60 + now.minute - startH * 60) / 60.0) *
                          hourH -
                      1,
                  left: 0,
                  right: 0,
                  child: const _NowLine(),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _TimedBlock extends StatelessWidget {
  const _TimedBlock({
    required this.event,
    required this.color,
    required this.onTap,
  });

  final CalendarEvent event;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final end = event.end;
    final time = end == null
        ? DateFormat('HH:mm').format(event.start)
        : '${DateFormat('HH:mm').format(event.start)} – ${DateFormat('HH:mm').format(end)}';
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(5, 3, 4, 3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                event.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  height: 1.15,
                ),
              ),
              Text(
                time,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.9),
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SportBlock extends StatelessWidget {
  const _SportBlock({required this.marker, this.onTap});

  final AgendaSportMarker marker;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color =
        marker.hockey ? const Color(0xFF7AD6D0) : const Color(0xFF7EB6FF);
    return Material(
      color: color.withValues(alpha: 0.85),
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(5, 3, 4, 3),
          child: Text(
            '${marker.time}  ${marker.label}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              height: 1.15,
            ),
          ),
        ),
      ),
    );
  }
}

class _NowLine extends StatelessWidget {
  const _NowLine();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: const BoxDecoration(
            color: Color(0xFFEA4335),
            shape: BoxShape.circle,
          ),
        ),
        const Expanded(
          child: Divider(
            height: 2,
            thickness: 2,
            color: Color(0xFFEA4335),
          ),
        ),
      ],
    );
  }
}

class _MonthView extends StatelessWidget {
  const _MonthView({
    required this.month,
    required this.today,
    required this.events,
    required this.markers,
    required this.colorOf,
    required this.onEventTap,
    required this.onDayTap,
    this.onMatchTap,
  });

  final DateTime month;
  final DateTime today;
  final List<CalendarEvent> events;
  final List<AgendaSportMarker> markers;
  final Color Function(String) colorOf;
  final ValueChanged<CalendarEvent> onEventTap;
  final ValueChanged<DateTime> onDayTap;
  final VoidCallback? onMatchTap;

  @override
  Widget build(BuildContext context) {
    final first = DateTime(month.year, month.month, 1);
    final gridStart = first.subtract(Duration(days: (first.weekday + 6) % 7));
    const labels = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'];
    return Column(
      children: [
        Row(
          children: [
            for (final l in labels)
              Expanded(
                child: Text(
                  l,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.45),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Expanded(
          child: Column(
            children: [
              for (var w = 0; w < 6; w++)
                Expanded(
                  child: _MonthWeekRow(
                    weekStart: gridStart.add(Duration(days: w * 7)),
                    month: month.month,
                    today: today,
                    events: events,
                    markers: markers,
                    colorOf: colorOf,
                    onEventTap: onEventTap,
                    onMatchTap: onMatchTap,
                    onDayTap: onDayTap,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MonthWeekRow extends StatelessWidget {
  const _MonthWeekRow({
    required this.weekStart,
    required this.month,
    required this.today,
    required this.events,
    required this.markers,
    required this.colorOf,
    required this.onEventTap,
    required this.onDayTap,
    this.onMatchTap,
  });

  final DateTime weekStart;
  final int month;
  final DateTime today;
  final List<CalendarEvent> events;
  final List<AgendaSportMarker> markers;
  final Color Function(String) colorOf;
  final ValueChanged<CalendarEvent> onEventTap;
  final ValueChanged<DateTime> onDayTap;
  final VoidCallback? onMatchTap;

  @override
  Widget build(BuildContext context) {
    final days = List.generate(7, (i) => weekStart.add(Duration(days: i)));
    final packed = AgendaHelpers.packAllDayWeek(events, weekStart);
    final lanes = packed.isEmpty
        ? 0
        : packed.map((s) => s.lane).reduce((a, b) => a > b ? a : b) + 1;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        children: [
          Row(
            children: [
              for (final d in days)
                Expanded(
                  child: InkWell(
                    onTap: () => onDayTap(d),
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Center(
                        child: Container(
                          width: 22,
                          height: 22,
                          alignment: Alignment.center,
                          decoration: d == today
                              ? const BoxDecoration(
                                  color: SalonTheme.accent,
                                  shape: BoxShape.circle,
                                )
                              : null,
                          child: Text(
                            '${d.day}',
                            style: TextStyle(
                              color: d.month == month
                                  ? (d == today
                                      ? Colors.white
                                      : Colors.white.withValues(alpha: 0.88))
                                  : Colors.white.withValues(alpha: 0.28),
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (lanes > 0)
            SizedBox(
              height: lanes * 16.0,
              child: LayoutBuilder(
                builder: (context, c) {
                  final colW = c.maxWidth / 7;
                  return Stack(
                    children: [
                      for (final s in packed.take(14))
                        if (s.lane < 2)
                          Positioned(
                            left: s.startCol * colW + 1,
                            width: (s.endCol - s.startCol + 1) * colW - 2,
                            top: s.lane * 16.0,
                            height: 14,
                            child: _AllDayBar(
                              event: s.event,
                              color:
                                  colorOf(AgendaHelpers.calendarName(s.event)),
                              continuesLeft:
                                  AgendaHelpers.dayOnly(s.event.start)
                                      .isBefore(weekStart),
                              continuesRight:
                                  AgendaHelpers.lastInclusiveDay(s.event)
                                      .isAfter(days.last),
                              onTap: () => onEventTap(s.event),
                            ),
                          ),
                    ],
                  );
                },
              ),
            ),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final d in days)
                  Expanded(
                    child: _MonthDayExtras(
                      day: d,
                      inMonth: d.month == month,
                      events: events,
                      markers: markers,
                      colorOf: colorOf,
                      onEventTap: onEventTap,
                      onMatchTap: onMatchTap,
                      onDayTap: onDayTap,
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

class _MonthDayExtras extends StatelessWidget {
  const _MonthDayExtras({
    required this.day,
    required this.inMonth,
    required this.events,
    required this.markers,
    required this.colorOf,
    required this.onEventTap,
    required this.onDayTap,
    this.onMatchTap,
  });

  final DateTime day;
  final bool inMonth;
  final List<CalendarEvent> events;
  final List<AgendaSportMarker> markers;
  final Color Function(String) colorOf;
  final ValueChanged<CalendarEvent> onEventTap;
  final ValueChanged<DateTime> onDayTap;
  final VoidCallback? onMatchTap;

  @override
  Widget build(BuildContext context) {
    final timed = events
        .where((e) => !e.allDay && AgendaHelpers.occursOn(e, day))
        .toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    final day0 = DateTime(day.year, day.month, day.day);
    final dayMarkers = markers.where((m) {
      final s = DateTime(m.date.year, m.date.month, m.date.day);
      return s == day0;
    }).toList();
    final chips = <Widget>[
      for (final m in dayMarkers.take(1))
        _MonthChip(
          label: m.label,
          color: m.hockey ? const Color(0xFF7AD6D0) : const Color(0xFF7EB6FF),
          onTap: onMatchTap ?? () => onDayTap(day),
        ),
      for (final e in timed.take(2))
        _MonthChip(
          label: e.title,
          color: colorOf(AgendaHelpers.calendarName(e)),
          onTap: () => onEventTap(e),
        ),
    ];
    return Opacity(
      opacity: inMonth ? 1 : 0.4,
      child: InkWell(
        onTap: () => onDayTap(day),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: chips.take(3).toList(),
          ),
        ),
      ),
    );
  }
}

class _MonthChip extends StatelessWidget {
  const _MonthChip({
    required this.label,
    required this.color,
    required this.onTap,
  });

  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: color.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(4),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(4),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 9,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _YearView extends StatelessWidget {
  const _YearView({
    required this.year,
    required this.today,
    required this.events,
    required this.onMonthTap,
  });

  final int year;
  final DateTime today;
  final List<CalendarEvent> events;
  final ValueChanged<int> onMonthTap;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 1.15,
      ),
      itemCount: 12,
      itemBuilder: (context, i) {
        final month = i + 1;
        return _YearMonthCard(
          year: year,
          month: month,
          today: today,
          events: events,
          onTap: () => onMonthTap(month),
        );
      },
    );
  }
}

class _YearMonthCard extends StatelessWidget {
  const _YearMonthCard({
    required this.year,
    required this.month,
    required this.today,
    required this.events,
    required this.onTap,
  });

  final int year;
  final int month;
  final DateTime today;
  final List<CalendarEvent> events;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final first = DateTime(year, month, 1);
    final gridStart = first.subtract(Duration(days: (first.weekday + 6) % 7));
    final title = DateFormat('MMMM', 'fr_FR').format(first);
    return Material(
      color: Colors.white.withValues(alpha: 0.04),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title[0].toUpperCase() + title.substring(1),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Expanded(
                child: Column(
                  children: [
                    for (var w = 0; w < 6; w++)
                      Expanded(
                        child: Row(
                          children: [
                            for (var d = 0; d < 7; d++)
                              Expanded(
                                child: Builder(
                                  builder: (context) {
                                    final day = gridStart
                                        .add(Duration(days: w * 7 + d));
                                    final inMonth = day.month == month;
                                    final has = inMonth &&
                                        events.any((e) =>
                                            AgendaHelpers.occursOn(e, day));
                                    final isToday = day == today;
                                    return Center(
                                      child: Container(
                                        width: 14,
                                        height: 14,
                                        alignment: Alignment.center,
                                        decoration: isToday
                                            ? const BoxDecoration(
                                                color: SalonTheme.accent,
                                                shape: BoxShape.circle,
                                              )
                                            : has
                                                ? BoxDecoration(
                                                    color: SalonTheme.accent
                                                        .withValues(
                                                            alpha: 0.28),
                                                    shape: BoxShape.circle,
                                                  )
                                                : null,
                                        child: Text(
                                          inMonth ? '${day.day}' : '',
                                          style: TextStyle(
                                            color: isToday
                                                ? Colors.white
                                                : Colors.white.withValues(
                                                    alpha: inMonth ? 0.75 : 0,
                                                  ),
                                            fontSize: 8,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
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
        final past = e.allDay
            ? AgendaHelpers.lastInclusiveDay(e).isBefore(
                DateTime(now.year, now.month, now.day),
              )
            : e.start.isBefore(now);
        final when = e.allDay
            ? AgendaHelpers.scheduleLabel(e)
            : '${DateFormat('EEEE d MMMM', 'fr_FR').format(e.start)} · ${DateFormat('HH:mm').format(e.start)}';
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
                          '$when'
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
