import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import '../services/agenda_helpers.dart';
import '../services/event_theme.dart';
import '../theme.dart';
import 'chrome.dart';
import 'event_theme_effects.dart';

class CalendarPanel extends StatelessWidget {
  const CalendarPanel({
    super.key,
    required this.events,
    required this.now,
    this.usingDemo = false,
    this.staleLabel,
    this.errors = const [],
    this.onOpen,
    this.onEventTap,
  });

  final List<CalendarEvent> events;
  final DateTime now;
  final bool usingDemo;
  final String? staleLabel;

  /// Erreurs iCal lisibles (pas de TimeoutException brut).
  final List<String> errors;

  /// Clic → page Agenda.
  final VoidCallback? onOpen;

  /// Clic sur un événement → fiche détail.
  final ValueChanged<CalendarEvent>? onEventTap;

  @override
  Widget build(BuildContext context) {
    // GlassCard hors du ticker → le BackdropFilter ne se reconstruit pas
    // chaque seconde (source fréquente de clinotement sur le Pi).
    return GlassCard(
      onTap: onOpen,
      child: _CalendarLiveBody(
        events: events,
        now: now,
        usingDemo: usingDemo,
        staleLabel: staleLabel,
        errors: errors,
        onEventTap: onEventTap,
      ),
    );
  }
}

class _CalendarLiveBody extends StatefulWidget {
  const _CalendarLiveBody({
    required this.events,
    required this.now,
    required this.usingDemo,
    required this.staleLabel,
    required this.errors,
    this.onEventTap,
  });

  final List<CalendarEvent> events;
  final DateTime now;
  final bool usingDemo;
  final String? staleLabel;
  final List<String> errors;
  final ValueChanged<CalendarEvent>? onEventTap;

  @override
  State<_CalendarLiveBody> createState() => _CalendarLiveBodyState();
}

class _CalendarLiveBodyState extends State<_CalendarLiveBody> {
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
  void didUpdateWidget(covariant _CalendarLiveBody oldWidget) {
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

  @override
  Widget build(BuildContext context) {
    final events = AgendaHelpers.upcomingEvents(widget.events, _now);
    final next = AgendaHelpers.nextEvent(events, _now);
    final soon = next != null && AgendaHelpers.isSoon(next, _now);
    final nextTheme = next == null
        ? const EventTheme(EventThemeKind.none)
        : EventTheme.detect(next.title);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const SectionLabel('Prochain'),
            const Spacer(),
            if (widget.staleLabel != null)
              Text(
                widget.staleLabel!,
                style: const TextStyle(
                  fontFamily: SalonTheme.uiFont,
                  fontFamilyFallback: SalonTheme.fontFallbacks,
                  color: SalonTheme.danger,
                  fontSize: 11,
                ),
              )
            else if (widget.usingDemo)
              const Text(
                ':8080',
                style: TextStyle(
                  fontFamily: SalonTheme.uiFont,
                  fontFamilyFallback: SalonTheme.fontFallbacks,
                  color: SalonTheme.sandDim,
                  fontSize: 12,
                  letterSpacing: 0.8,
                ),
              ),
          ],
        ),
        if (next != null) ...[
          const SizedBox(height: 12),
          _HeroEventCard(
            event: next,
            now: _now,
            soon: soon,
            theme: nextTheme,
          ),
        ],
        if (widget.errors.isNotEmpty) ...[
          const SizedBox(height: 10),
          ...widget.errors.take(3).map(
            (msg) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color: SalonTheme.surfaceDanger,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: SalonTheme.danger.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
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
                          fontSize: 12,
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
        const SizedBox(height: 12),
        const SectionLabel('Agenda'),
        const SizedBox(height: 10),
        Expanded(
          child: Builder(
            builder: (context) {
              final list = next == null
                  ? events
                  : events
                      .where((e) =>
                          !(identical(e, next) ||
                              (e.title == next.title &&
                                  e.start == next.start &&
                                  e.calendarName == next.calendarName)))
                      .toList();
              if (events.isEmpty) {
                return Center(
                  child: Text(
                    widget.errors.isNotEmpty
                        ? 'Aucun événement (agendas en erreur)'
                        : 'Ajoute tes agendas sur :8080',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: SalonTheme.muted),
                  ),
                );
              }
              if (list.isEmpty) {
                return const Center(
                  child: Text(
                    'Rien d’autre de prévu',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: SalonTheme.muted),
                  ),
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.only(bottom: 6),
                clipBehavior: Clip.hardEdge,
                itemCount: list.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final event = list[index];
                  return _EventRow(
                    key: ValueKey(
                      '${event.calendarName}|${event.title}|${event.start.toIso8601String()}',
                    ),
                    event: event,
                    now: _now,
                    onTap: widget.onEventTap == null
                        ? null
                        : () => widget.onEventTap!(event),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _HeroEventCard extends StatelessWidget {
  const _HeroEventCard({
    required this.event,
    required this.now,
    required this.soon,
    required this.theme,
  });

  final CalendarEvent event;
  final DateTime now;
  final bool soon;
  final EventTheme theme;

  @override
  Widget build(BuildContext context) {
    final colors = _heroColors(theme, soon);

    return ClipRRect(
      borderRadius: SalonTheme.radiusMd,
      child: Stack(
        children: [
          // Fond
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: colors.gradient,
                ),
                borderRadius: SalonTheme.radiusMd,
                border: Border.all(
                  color: colors.border.withValues(alpha: soon ? 0.8 : 0.5),
                  width: theme.isSpecial ? 1.5 : (soon ? 1.2 : 1),
                ),
                boxShadow: theme.isSpecial
                    ? [
                        BoxShadow(
                          color: colors.border.withValues(alpha: 0.28),
                          blurRadius: 20,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : null,
              ),
            ),
          ),
          // FX derrière le texte (évite flocons par-dessus les titres).
          if (theme.isSpecial)
            Positioned.fill(
              child: IgnorePointer(
                child: Opacity(
                  opacity: 0.85,
                  child: EventThemeEffects(kind: theme.kind, dense: !soon),
                ),
              ),
            ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              theme.isSpecial ? 24 : 16,
              14,
              16,
              14,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        AgendaHelpers.countdownLabel(event, now).toUpperCase(),
                        style: TextStyle(
                          fontFamily: SalonTheme.uiFont,
                          fontFamilyFallback: SalonTheme.fontFallbacks,
                          color: colors.label,
                          fontWeight: FontWeight.w700,
                          fontSize: soon ? 18 : 15,
                          letterSpacing: 1.4,
                          shadows: const [
                            Shadow(
                              color: Color(0xAA000000),
                              blurRadius: 8,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (theme.isSpecial)
                      EventThemeBadge(
                        theme: theme,
                        size: soon ? 22 : 18,
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  event.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: SalonTheme.displayFont,
                    fontFamilyFallback: SalonTheme.fontFallbacks,
                    color: theme.kind == EventThemeKind.christmas
                        ? const Color(0xFFFFF6E0)
                        : Colors.white,
                    fontWeight: FontWeight.w400,
                    fontSize: soon ? 26 : 22,
                    height: 1.15,
                    letterSpacing: -0.3,
                    shadows: const [
                      Shadow(
                        color: Color(0xAA000000),
                        blurRadius: 8,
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

  static ({List<Color> gradient, Color border, Color label}) _heroColors(
    EventTheme theme,
    bool soon,
  ) {
    switch (theme.kind) {
      case EventThemeKind.christmas:
        return (
          gradient: soon
              ? const [
                  Color(0xCC6E1420),
                  Color(0xAA1A4D35),
                  Color(0x99401610),
                ]
              : const [
                  Color(0x996E1420),
                  Color(0x771A4D35),
                  Color(0x66301810),
                ],
          border: const Color(0xFFFFD27A),
          label: const Color(0xFFFFE7B0),
        );
      case EventThemeKind.birthday:
        return (
          gradient: soon
              ? const [Color(0xAA7B3FE4), Color(0x66E85D9A)]
              : const [Color(0x667B3FE4), Color(0x33E85D9A)],
          border: const Color(0xFFFFB347),
          label: const Color(0xFFFFE0A8),
        );
      case EventThemeKind.wedding:
        return (
          gradient: soon
              ? const [Color(0xAAD4A574), Color(0x668B6B4A)]
              : const [Color(0x66D4A574), Color(0x338B6B4A)],
          border: const Color(0xFFF0D9B5),
          label: const Color(0xFFFFF0DC),
        );
      case EventThemeKind.valentine:
        return (
          gradient: soon
              ? const [Color(0xAAC2185B), Color(0x668B1538)]
              : const [Color(0x66C2185B), Color(0x338B1538)],
          border: const Color(0xFFFF8AB5),
          label: const Color(0xFFFFD0E0),
        );
      case EventThemeKind.none:
        return (
          gradient: soon
              ? const [Color(0x886EA8FF), Color(0x443A6BB5)]
              : const [Color(0x446EA8FF), Color(0x221E3A5F)],
          border: const Color(0xFF6EA8FF),
          label: soon ? const Color(0xFFE8F1FF) : const Color(0xFFB3D0FF),
        );
    }
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({
    super.key,
    required this.event,
    required this.now,
    this.onTap,
  });

  final CalendarEvent event;
  final DateTime now;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final sameDay = event.start.year == now.year &&
        event.start.month == now.month &&
        event.start.day == now.day;
    final when = event.allDay
        ? 'Journée'
        : DateFormat('HH:mm').format(event.start);
    final day = sameDay
        ? 'aujourd’hui'
        : DateFormat('EEE d MMM', 'fr_FR').format(event.start);
    final calendar = AgendaHelpers.calendarName(event);
    final theme = EventTheme.detect(event.title);
    final accent = _rowAccent(theme);

    final body = ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: accent.bg,
                borderRadius: BorderRadius.circular(12),
                border: accent.border != null
                    ? Border.all(color: accent.border!, width: 1.1)
                    : null,
                boxShadow: theme.isSpecial
                    ? [
                        BoxShadow(
                          color: (accent.border ?? accent.time)
                              .withValues(alpha: 0.22),
                          blurRadius: 12,
                        ),
                      ]
                    : null,
              ),
            ),
          ),
          if (theme.isSpecial)
            Positioned.fill(
              child: IgnorePointer(
                child: Opacity(
                  opacity: 0.75,
                  child: EventThemeEffects(kind: theme.kind, dense: true),
                ),
              ),
            ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              theme.isSpecial ? 10 : 0,
              theme.isSpecial ? 8 : 0,
              theme.isSpecial ? 8 : 0,
              theme.isSpecial ? 8 : 0,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 78,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        when,
                        style: TextStyle(
                          color: accent.time,
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                          shadows: theme.isSpecial
                              ? const [
                                  Shadow(
                                    color: Color(0x99000000),
                                    blurRadius: 6,
                                  ),
                                ]
                              : null,
                        ),
                      ),
                      Text(
                        day,
                        style: const TextStyle(
                          color: SalonTheme.muted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 1,
                  height: 42,
                  margin: const EdgeInsets.only(right: 14, top: 2),
                  color: accent.line,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              calendar,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: SalonTheme.sandDim,
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ),
                          if (theme.isSpecial)
                            EventThemeBadge(theme: theme, size: 15),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        event.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              shadows: theme.isSpecial
                                  ? const [
                                      Shadow(
                                        color: Color(0x99000000),
                                        blurRadius: 6,
                                      ),
                                    ]
                                  : null,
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
    if (onTap == null) return body;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: body,
    );
  }

  static ({Color? bg, Color? border, Color time, Color line}) _rowAccent(
    EventTheme theme,
  ) {
    switch (theme.kind) {
      case EventThemeKind.christmas:
        return (
          bg: const Color(0x556E1420),
          border: const Color(0x88FFD27A),
          time: const Color(0xFFFFD27A),
          line: const Color(0x88FFD27A),
        );
      case EventThemeKind.birthday:
        return (
          bg: const Color(0x337B3FE4),
          border: const Color(0x55FFB347),
          time: const Color(0xFFFFB347),
          line: const Color(0x66FFB347),
        );
      case EventThemeKind.wedding:
        return (
          bg: const Color(0x33D4A574),
          border: const Color(0x55F0D9B5),
          time: const Color(0xFFF0D9B5),
          line: const Color(0x66F0D9B5),
        );
      case EventThemeKind.valentine:
        return (
          bg: const Color(0x33C2185B),
          border: const Color(0x55FF8AB5),
          time: const Color(0xFFFF8AB5),
          line: const Color(0x66FF8AB5),
        );
      case EventThemeKind.none:
        return (
          bg: null,
          border: null,
          time: SalonTheme.accent,
          line: SalonTheme.line,
        );
    }
  }
}

