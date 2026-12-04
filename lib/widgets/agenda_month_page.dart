import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import '../services/agenda_helpers.dart';
import '../theme.dart';
import 'chrome.dart';

/// Agenda style Google Calendar — vue mois.
class AgendaPage extends StatefulWidget {
  const AgendaPage({
    super.key,
    required this.events,
    required this.now,
    this.usingDemo = false,
    this.onRefresh,
  });

  final List<CalendarEvent> events;
  final DateTime now;
  final bool usingDemo;
  final VoidCallback? onRefresh;

  @override
  State<AgendaPage> createState() => _AgendaPageState();
}

class _AgendaPageState extends State<AgendaPage> {
  late DateTime _month;
  String? _calendarFilter;

  @override
  void initState() {
    super.initState();
    _month = DateTime(widget.now.year, widget.now.month);
  }

  List<String> get _calendars {
    final set = <String>{};
    for (final e in widget.events) {
      final l = e.label.trim().isEmpty ? 'autre' : e.label.trim().toLowerCase();
      set.add(l);
    }
    final list = set.toList()..sort();
    return list;
  }

  List<CalendarEvent> get _filtered {
    if (_calendarFilter == null) return widget.events;
    return widget.events.where((e) {
      final l = e.label.trim().isEmpty ? 'autre' : e.label.trim().toLowerCase();
      return l == _calendarFilter;
    }).toList();
  }

  Color _labelColor(String label) {
    switch (label.toLowerCase()) {
      case 'famille':
        return SalonTheme.tagFamille;
      case 'perso':
        return const Color(0xFF7EB6FF);
      default:
        return SalonTheme.accent;
    }
  }

  void _shiftMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
    });
  }

  List<DateTime> _daysInGrid() {
    final first = DateTime(_month.year, _month.month, 1);
    // Lundi = 1 … Dimanche = 7
    final startOffset = (first.weekday + 6) % 7; // 0 = lundi
    final gridStart = first.subtract(Duration(days: startOffset));
    return List.generate(42, (i) => gridStart.add(Duration(days: i)));
  }

  List<CalendarEvent> _eventsOn(DateTime day) {
    final d = DateTime(day.year, day.month, day.day);
    final list = _filtered.where((e) {
      final s = DateTime(e.start.year, e.start.month, e.start.day);
      return s == d;
    }).toList()
      ..sort((a, b) {
        if (a.allDay != b.allDay) return a.allDay ? -1 : 1;
        return a.start.compareTo(b.start);
      });
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final days = _daysInGrid();
    final monthLabel = DateFormat('MMMM yyyy', 'fr_FR').format(_month);
    final today = DateTime(widget.now.year, widget.now.month, widget.now.day);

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
              _HeaderBtn(
                label: 'Aujourd’hui',
                onTap: () => setState(() {
                  _month = DateTime(widget.now.year, widget.now.month);
                }),
              ),
              IconButton(
                onPressed: () => _shiftMonth(-1),
                icon: const Icon(Icons.chevron_left_rounded),
                color: Colors.white70,
              ),
              IconButton(
                onPressed: () => _shiftMonth(1),
                icon: const Icon(Icons.chevron_right_rounded),
                color: Colors.white70,
              ),
              Text(
                monthLabel[0].toUpperCase() + monthLabel.substring(1),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              if (widget.usingDemo)
                const Text(
                  'Mode démo',
                  style: TextStyle(color: SalonTheme.muted, fontSize: 12),
                ),
              if (widget.onRefresh != null)
                IconButton(
                  onPressed: widget.onRefresh,
                  icon: const Icon(Icons.refresh_rounded, size: 20),
                  color: SalonTheme.muted,
                ),
            ],
          ),
          const SizedBox(height: 6),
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
                    label: c[0].toUpperCase() + c.substring(1),
                    selected: _calendarFilter == c,
                    color: _labelColor(c),
                    onTap: () => setState(() => _calendarFilter = c),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          // Jours de la semaine
          Row(
            children: [
              for (final w in const [
                'Lun.',
                'Mar.',
                'Mer.',
                'Jeu.',
                'Ven.',
                'Sam.',
                'Dim.',
              ])
                Expanded(
                  child: Text(
                    w,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.45),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Expanded(
            child: Column(
              children: [
                for (var row = 0; row < 6; row++)
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var col = 0; col < 7; col++)
                          Expanded(
                            child: _DayCell(
                              day: days[row * 7 + col],
                              inMonth: days[row * 7 + col].month == _month.month,
                              isToday: days[row * 7 + col] == today,
                              events: _eventsOn(days[row * 7 + col]),
                              colorOf: _labelColor,
                              onEventTap: (e) => _showEvent(e),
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
    );
  }

  void _showEvent(CalendarEvent e) {
    final when = e.allDay
        ? DateFormat('EEEE d MMMM', 'fr_FR').format(e.start)
        : DateFormat('EEEE d MMMM · HH:mm', 'fr_FR').format(e.start);
    final countdown = AgendaHelpers.countdownLabel(e, widget.now);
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
              Text(countdown, style: const TextStyle(color: Color(0xFFB3D0FF))),
            ],
            if (e.label.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('Agenda : ${e.label}',
                  style: const TextStyle(color: SalonTheme.sand)),
            ],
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

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.inMonth,
    required this.isToday,
    required this.events,
    required this.colorOf,
    required this.onEventTap,
  });

  final DateTime day;
  final bool inMonth;
  final bool isToday;
  final List<CalendarEvent> events;
  final Color Function(String) colorOf;
  final ValueChanged<CalendarEvent> onEventTap;

  @override
  Widget build(BuildContext context) {
    final shown = events.take(4).toList();
    final more = events.length - shown.length;

    return Container(
      margin: const EdgeInsets.all(1),
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 2),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: inMonth ? 0.04 : 0.015),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Align(
            alignment: Alignment.topRight,
            child: Container(
              width: 24,
              height: 24,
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
                      : Colors.white.withValues(alpha: inMonth ? 0.85 : 0.28),
                  fontSize: 12,
                  fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ),
          const SizedBox(height: 2),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (final e in shown)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: _EventChip(
                      event: e,
                      color: colorOf(
                        e.label.trim().isEmpty
                            ? 'autre'
                            : e.label.trim().toLowerCase(),
                      ),
                      onTap: () => onEventTap(e),
                    ),
                  ),
                if (more > 0)
                  Text(
                    '+$more',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.45),
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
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

class _EventChip extends StatelessWidget {
  const _EventChip({
    required this.event,
    required this.color,
    required this.onTap,
  });

  final CalendarEvent event;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (event.allDay) {
      return Material(
        color: color.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(4),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(4),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            child: Text(
              event.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      );
    }

    final time = DateFormat('H:mm').format(event.start);
    return InkWell(
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 3),
          Expanded(
            child: Text(
              '$time ${event.title}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.88),
                fontSize: 10,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderBtn extends StatelessWidget {
  const _HeaderBtn({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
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
      color: selected ? color.withValues(alpha: 0.9) : Colors.white.withValues(alpha: 0.06),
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
