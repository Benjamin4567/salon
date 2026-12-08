import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import '../services/agenda_helpers.dart';
import '../services/event_theme.dart';
import '../theme.dart';
import 'chrome.dart';

class CalendarPanel extends StatelessWidget {
  const CalendarPanel({
    super.key,
    required this.events,
    required this.now,
    this.usingDemo = false,
    this.staleLabel,
    this.errors = const [],
  });

  final List<CalendarEvent> events;
  final DateTime now;
  final bool usingDemo;
  final String? staleLabel;

  /// Erreurs iCal lisibles (pas de TimeoutException brut).
  final List<String> errors;

  @override
  Widget build(BuildContext context) {
    final next = AgendaHelpers.nextEvent(events, now);
    final soon = next != null && AgendaHelpers.isSoon(next, now);
    final nextTheme =
        next == null ? const EventTheme(EventThemeKind.none) : EventTheme.detect(next.title);

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const SectionLabel('Aujourd’hui'),
              const Spacer(),
              if (staleLabel != null)
                Text(
                  staleLabel!,
                  style: const TextStyle(
                    fontFamily: SalonTheme.uiFont,
                    fontFamilyFallback: SalonTheme.fontFallbacks,
                    color: SalonTheme.danger,
                    fontSize: 11,
                  ),
                )
              else if (usingDemo)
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
              now: now,
              soon: soon,
              theme: nextTheme,
            ),
          ],
          if (errors.isNotEmpty) ...[
            const SizedBox(height: 10),
            ...errors.take(3).map(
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
                // Le prochain RDV est déjà dans le hero — pas de doublon en liste.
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
                      errors.isNotEmpty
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
                      now: now,
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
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
    final icon = theme.icon;

    return ClipRRect(
      borderRadius: SalonTheme.radiusMd,
      child: Stack(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: colors.gradient,
              ),
              borderRadius: SalonTheme.radiusMd,
              border: Border.all(
                color: colors.border.withValues(alpha: soon ? 0.75 : 0.45),
                width: theme.kind == EventThemeKind.christmas
                    ? 1.4
                    : (soon ? 1.2 : 1),
              ),
              boxShadow: theme.kind == EventThemeKind.christmas
                  ? [
                      BoxShadow(
                        color: const Color(0xFFFFD27A).withValues(alpha: 0.22),
                        blurRadius: 18,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: Padding(
              padding: EdgeInsets.only(
                left: theme.kind == EventThemeKind.christmas ? 8 : 0,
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
                          ),
                        ),
                      ),
                      if (icon != null)
                        Icon(
                          icon,
                          size: soon ? 22 : 18,
                          color: theme.iconColor ?? colors.label,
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
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (theme.kind == EventThemeKind.christmas) ...[
            const Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              child: IgnorePointer(
                child: _ChristmasRibbon(),
              ),
            ),
            const Positioned.fill(
              child: IgnorePointer(
                child: _SnowflakeOverlay(density: 16, fancy: true),
              ),
            ),
            const Positioned.fill(
              child: IgnorePointer(
                child: _BokehOverlay(),
              ),
            ),
          ],
          if (theme.kind == EventThemeKind.birthday)
            const Positioned.fill(
              child: IgnorePointer(
                child: _FireworksOverlay(sparkCount: 14),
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
  const _EventRow({super.key, required this.event, required this.now});

  final CalendarEvent event;
  final DateTime now;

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
    final icon = theme.icon;

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Stack(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: accent.bg,
              borderRadius: BorderRadius.circular(12),
              border: accent.border != null
                  ? Border.all(color: accent.border!)
                  : null,
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                theme.isSpecial ? 8 : 0,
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
                            if (icon != null)
                              Icon(
                                icon,
                                size: 16,
                                color: theme.iconColor ?? accent.time,
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          event.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (theme.kind == EventThemeKind.christmas) ...[
            const Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              child: IgnorePointer(child: _ChristmasRibbon(width: 4)),
            ),
            const Positioned.fill(
              child: IgnorePointer(
                child: _SnowflakeOverlay(density: 9, fancy: true),
              ),
            ),
          ],
          if (theme.kind == EventThemeKind.birthday)
            const Positioned.fill(
              child: IgnorePointer(
                child: _FireworksOverlay(sparkCount: 10),
              ),
            ),
        ],
      ),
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

class _ChristmasRibbon extends StatelessWidget {
  const _ChristmasRibbon({this.width = 6});

  final double width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFFFFD27A),
              Color(0xFFE8C47A),
              Color(0xFFB8873C),
              Color(0xFFFFD27A),
            ],
          ),
        ),
      ),
    );
  }
}

class _BokehOverlay extends StatefulWidget {
  const _BokehOverlay();

  @override
  State<_BokehOverlay> createState() => _BokehOverlayState();
}

class _BokehOverlayState extends State<_BokehOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctl;
  late final List<_Bokeh> _lights;

  @override
  void initState() {
    super.initState();
    final rng = math.Random(3);
    const palette = [
      Color(0xFFFFD27A),
      Color(0xFFFF8A8A),
      Color(0xFF7CFFB2),
      Color(0xFFFFF1C1),
    ];
    _lights = List.generate(8, (i) {
      return _Bokeh(
        x: 0.12 + rng.nextDouble() * 0.8,
        y: 0.15 + rng.nextDouble() * 0.7,
        r: 3 + rng.nextDouble() * 5,
        phase: rng.nextDouble(),
        color: palette[i % palette.length],
      );
    });
    _ctl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctl,
      builder: (context, _) {
        return CustomPaint(
          painter: _BokehPainter(lights: _lights, t: _ctl.value),
        );
      },
    );
  }
}

class _Bokeh {
  const _Bokeh({
    required this.x,
    required this.y,
    required this.r,
    required this.phase,
    required this.color,
  });

  final double x;
  final double y;
  final double r;
  final double phase;
  final Color color;
}

class _BokehPainter extends CustomPainter {
  _BokehPainter({required this.lights, required this.t});

  final List<_Bokeh> lights;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    for (final l in lights) {
      final pulse = 0.35 + 0.65 * ((math.sin((t + l.phase) * math.pi * 2) + 1) / 2);
      final paint = Paint()
        ..color = l.color.withValues(alpha: 0.18 + 0.35 * pulse)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
      canvas.drawCircle(
        Offset(l.x * size.width, l.y * size.height),
        l.r * (0.8 + 0.4 * pulse),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BokehPainter oldDelegate) =>
      oldDelegate.t != t;
}

class _SnowflakeOverlay extends StatefulWidget {
  const _SnowflakeOverlay({this.density = 8, this.fancy = false});

  final int density;
  final bool fancy;

  @override
  State<_SnowflakeOverlay> createState() => _SnowflakeOverlayState();
}

class _SnowflakeOverlayState extends State<_SnowflakeOverlay>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  late final List<_Flake> _flakes;
  /// Secondes écoulées — ne revient jamais à 0 (évite le « saut » du repeat).
  double _seconds = 0;

  @override
  void initState() {
    super.initState();
    final rng = math.Random(7);
    _flakes = List.generate(widget.density, (_) {
      return _Flake(
        x: rng.nextDouble(),
        y: rng.nextDouble(),
        size: widget.fancy
            ? 3.2 + rng.nextDouble() * 4.5
            : 2 + rng.nextDouble() * 3.5,
        // Fraction de hauteur / seconde (chute douce continue).
        speed: 0.035 + rng.nextDouble() * 0.055,
        drift: (rng.nextDouble() - 0.5) * 0.04,
        spin: (rng.nextDouble() - 0.5) * 0.35,
      );
    });
    _ticker = createTicker((elapsed) {
      final next = elapsed.inMicroseconds / 1e6;
      if ((next - _seconds).abs() < 1 / 90) return;
      setState(() => _seconds = next);
    })..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _SnowflakePainter(
        flakes: _flakes,
        t: _seconds,
        fancy: widget.fancy,
      ),
    );
  }
}

class _Flake {
  const _Flake({
    required this.x,
    required this.y,
    required this.size,
    required this.speed,
    required this.drift,
    this.spin = 0,
  });

  final double x;
  final double y;
  final double size;
  final double speed;
  final double drift;
  final double spin;
}

class _SnowflakePainter extends CustomPainter {
  _SnowflakePainter({
    required this.flakes,
    required this.t,
    required this.fancy,
  });

  final List<_Flake> flakes;
  final double t;
  final bool fancy;

  @override
  void paint(Canvas canvas, Size size) {
    for (final f in flakes) {
      // Modulo positif fluide : le temps t croît sans reset.
      final yNorm = (f.y + t * f.speed) % 1.0;
      final xNorm = (f.x + t * f.drift) % 1.0;
      final y = (yNorm < 0 ? yNorm + 1 : yNorm) * size.height;
      final x = (xNorm < 0 ? xNorm + 1 : xNorm) * size.width;
      final paint = Paint()
        ..color = Colors.white.withValues(alpha: fancy ? 0.78 : 0.55)
        ..strokeWidth = fancy ? 1.2 : 1
        ..style = fancy ? PaintingStyle.stroke : PaintingStyle.fill
        ..strokeCap = StrokeCap.round;
      if (!fancy) {
        canvas.drawCircle(Offset(x, y), f.size, paint);
        continue;
      }
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(t * math.pi * 2 * f.spin);
      final arm = f.size;
      for (var i = 0; i < 3; i++) {
        canvas.drawLine(Offset(-arm, 0), Offset(arm, 0), paint);
        canvas.rotate(math.pi / 3);
      }
      canvas.drawCircle(Offset.zero, 1.1, paint..style = PaintingStyle.fill);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _SnowflakePainter oldDelegate) =>
      oldDelegate.t != t || oldDelegate.fancy != fancy;
}

class _FireworksOverlay extends StatefulWidget {
  const _FireworksOverlay({this.sparkCount = 12});

  final int sparkCount;

  @override
  State<_FireworksOverlay> createState() => _FireworksOverlayState();
}

class _FireworksOverlayState extends State<_FireworksOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctl;
  late final List<_Spark> _sparks;

  @override
  void initState() {
    super.initState();
    final rng = math.Random(21);
    const palette = [
      Color(0xFFFFB347),
      Color(0xFFFF6BCB),
      Color(0xFF7CFFB2),
      Color(0xFF6EC8FF),
      Color(0xFFFFE66D),
    ];
    _sparks = List.generate(widget.sparkCount, (i) {
      return _Spark(
        originX: 0.15 + rng.nextDouble() * 0.7,
        originY: 0.25 + rng.nextDouble() * 0.5,
        angle: rng.nextDouble() * math.pi * 2,
        dist: 10 + rng.nextDouble() * 28,
        size: 1.5 + rng.nextDouble() * 2.2,
        phase: rng.nextDouble(),
        color: palette[i % palette.length],
      );
    });
    _ctl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctl,
      builder: (context, _) {
        return CustomPaint(
          painter: _FireworksPainter(sparks: _sparks, t: _ctl.value),
        );
      },
    );
  }
}

class _Spark {
  const _Spark({
    required this.originX,
    required this.originY,
    required this.angle,
    required this.dist,
    required this.size,
    required this.phase,
    required this.color,
  });

  final double originX;
  final double originY;
  final double angle;
  final double dist;
  final double size;
  final double phase;
  final Color color;
}

class _FireworksPainter extends CustomPainter {
  _FireworksPainter({required this.sparks, required this.t});

  final List<_Spark> sparks;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    for (final s in sparks) {
      final local = (t + s.phase) % 1.0;
      final burst = Curves.easeOut.transform(local.clamp(0.0, 1.0));
      final fade = (1.0 - local).clamp(0.0, 1.0);
      final ox = s.originX * size.width;
      final oy = s.originY * size.height;
      final dx = math.cos(s.angle) * s.dist * burst;
      final dy = math.sin(s.angle) * s.dist * burst;
      final paint = Paint()
        ..color = s.color.withValues(alpha: 0.15 + 0.7 * fade);
      canvas.drawCircle(Offset(ox + dx, oy + dy), s.size, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _FireworksPainter oldDelegate) =>
      oldDelegate.t != t;
}
