import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import '../services/agenda_helpers.dart';
import '../theme.dart';
import 'chrome.dart';
import 'event_detail_sheet.dart';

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

  DateTime get _weekStart {
    final d = DateTime(_now.year, _now.month, _now.day);
    return d.subtract(Duration(days: (_now.weekday + 6) % 7));
  }

  List<DateTime> get _weekDays =>
      List.generate(7, (i) => _weekStart.add(Duration(days: i)));

  /// Prochains = à venir + en cours ; la semaine garde aussi le passé.
  List<CalendarEvent> get _upcoming =>
      AgendaHelpers.upcomingEvents(_filtered, _now);

  static const _palette = <Color>[
    Color(0xFFD50000),
    Color(0xFF1A73E8),
    Color(0xFF0B8043),
    Color(0xFF8E24AA),
    Color(0xFFE67C73),
    Color(0xFF039BE5),
    Color(0xFFF4511E),
    Color(0xFF616161),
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
            child: _mode == _AgendaMode.week
                ? _WeekView(
                    days: _weekDays,
                    today: today,
                    now: _now,
                    events: _filtered,
                    markers: widget.sportMarkers,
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
  });

  final List<DateTime> days;
  final DateTime today;
  final DateTime now;
  final List<CalendarEvent> events;
  final List<AgendaSportMarker> markers;
  final Color Function(String) colorOf;
  final ValueChanged<CalendarEvent> onEventTap;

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

  final _scroll = ScrollController();
  bool _didJump = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  DateTime get _weekStart => widget.days.first;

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
    final packed = AgendaHelpers.packAllDayWeek(widget.events, _weekStart);
    final lanes = packed.isEmpty
        ? 0
        : packed.map((s) => s.lane).reduce((a, b) => a > b ? a : b) + 1;
    final allDayH = lanes == 0 ? 8.0 : (lanes * (_laneH + 3) + 8);

    WidgetsBinding.instance.addPostFrameCallback((_) => _jumpToNow(startH));

    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFF7F8FA),
        borderRadius: BorderRadius.circular(14),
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
                  for (var i = 0; i < 7; i++)
                    Expanded(
                      child: _DayHeader(
                        label: _labels[i],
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
            const Divider(height: 1, thickness: 1, color: Color(0xFFDADCE0)),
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
                      for (var i = 0; i < 7; i++)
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
            color: isToday ? const Color(0xFF1A73E8) : const Color(0xFF70757A),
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
                  color: Color(0xFF1A73E8),
                  shape: BoxShape.circle,
                )
              : null,
          child: Text(
            '${day.day}',
            style: TextStyle(
              color: isToday ? Colors.white : const Color(0xFF3C4043),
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
              : const Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Text(
                      'JOURNÉE',
                      style: TextStyle(
                        color: Color(0xFF70757A),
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
              final colW = c.maxWidth / 7;
              return Stack(
                children: [
                  Row(
                    children: [
                      for (var i = 0; i < 7; i++)
                        Expanded(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: days[i] == today
                                  ? const Color(0x141A73E8)
                                  : Colors.transparent,
                              border: Border(
                                left: BorderSide(
                                  color: i == 0
                                      ? Colors.transparent
                                      : const Color(0xFFDADCE0),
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
              style: const TextStyle(
                color: Color(0xFF70757A),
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
            color: isToday ? const Color(0x0F1A73E8) : Colors.white,
            border: const Border(
              left: BorderSide(color: Color(0xFFDADCE0)),
            ),
          ),
          child: Stack(
            children: [
              for (var h = startH; h < endH; h++)
                Positioned(
                  top: (h - startH) * hourH,
                  left: 0,
                  right: 0,
                  child: const Divider(
                    height: 1,
                    thickness: 1,
                    color: Color(0xFFE8EAED),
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
                      child: _SportBlock(marker: m),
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
  const _SportBlock({required this.marker});

  final AgendaSportMarker marker;

  @override
  Widget build(BuildContext context) {
    final color =
        marker.hockey ? const Color(0xFF00897B) : const Color(0xFF1A73E8);
    return Material(
      color: color,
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
