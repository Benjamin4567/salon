import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../services/event_theme.dart';

/// Effets animés remarquables pour événements spéciaux (accueil).
class EventThemeEffects extends StatelessWidget {
  const EventThemeEffects({
    super.key,
    required this.kind,
    this.dense = false,
  });

  final EventThemeKind kind;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return switch (kind) {
      EventThemeKind.christmas => _ChristmasFx(dense: dense),
      EventThemeKind.birthday => _BirthdayFx(dense: dense),
      EventThemeKind.valentine => _ValentineFx(dense: dense),
      EventThemeKind.wedding => _WeddingFx(dense: dense),
      EventThemeKind.none => const SizedBox.shrink(),
    };
  }
}

/// Icône thème avec halo / pulse.
class EventThemeBadge extends StatefulWidget {
  const EventThemeBadge({
    super.key,
    required this.theme,
    this.size = 22,
  });

  final EventTheme theme;
  final double size;

  @override
  State<EventThemeBadge> createState() => _EventThemeBadgeState();
}

class _EventThemeBadgeState extends State<EventThemeBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctl;

  @override
  void initState() {
    super.initState();
    _ctl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final icon = widget.theme.icon;
    final color = widget.theme.iconColor ?? Colors.white;
    if (icon == null) return const SizedBox.shrink();

    return AnimatedBuilder(
      animation: _ctl,
      builder: (context, _) {
        final t = Curves.easeInOut.transform(_ctl.value);
        final glow = 0.25 + 0.45 * t;
        return Container(
          width: widget.size + 14,
          height: widget.size + 14,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                color.withValues(alpha: 0.35 * glow),
                color.withValues(alpha: 0.0),
              ],
            ),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.35 * glow),
                blurRadius: 10 + 8 * t,
              ),
            ],
          ),
          child: Transform.scale(
            scale: 0.92 + 0.1 * t,
            child: Icon(icon, size: widget.size, color: color),
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Christmas
// ---------------------------------------------------------------------------

class _ChristmasFx extends StatelessWidget {
  const _ChristmasFx({required this.dense});

  final bool dense;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const _ShimmerSweep(
          colors: [Color(0x00FFD27A), Color(0x55FFD27A), Color(0x00FFD27A)],
          period: Duration(seconds: 5),
        ),
        _SnowflakeField(
          density: dense ? 14 : 22,
          depthLayers: dense ? 2 : 3,
        ),
        if (!dense) const _TwinkleLights(count: 9),
        const Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          child: _GlowRibbon(width: 5),
        ),
      ],
    );
  }
}

class _GlowRibbon extends StatefulWidget {
  const _GlowRibbon({this.width = 5});

  final double width;

  @override
  State<_GlowRibbon> createState() => _GlowRibbonState();
}

class _GlowRibbonState extends State<_GlowRibbon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctl;

  @override
  void initState() {
    super.initState();
    _ctl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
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
        final g = 0.55 + 0.45 * _ctl.value;
        return Container(
          width: widget.width,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color.lerp(const Color(0xFFFFF1C1), const Color(0xFFFFD27A), g)!,
                const Color(0xFFE8C47A),
                const Color(0xFFB8873C),
                Color.lerp(const Color(0xFFFFD27A), const Color(0xFFFFF1C1), g)!,
              ],
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFFFD27A).withValues(alpha: 0.55 * g),
                blurRadius: 10,
                spreadRadius: 1,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _TwinkleLights extends StatefulWidget {
  const _TwinkleLights({this.count = 8});

  final int count;

  @override
  State<_TwinkleLights> createState() => _TwinkleLightsState();
}

class _TwinkleLightsState extends State<_TwinkleLights>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  late final List<_Bulb> _bulbs;
  double _t = 0;

  @override
  void initState() {
    super.initState();
    final rng = math.Random(42);
    const palette = [
      Color(0xFFFF5A5A),
      Color(0xFFFFD27A),
      Color(0xFF7CFFB2),
      Color(0xFF6EC8FF),
      Color(0xFFFF8AB5),
    ];
    _bulbs = List.generate(widget.count, (i) {
      return _Bulb(
        x: (i + 0.5) / widget.count,
        phase: rng.nextDouble(),
        color: palette[i % palette.length],
      );
    });
    _ticker = createTicker((e) {
      final n = e.inMicroseconds / 1e6;
      if ((n - _t).abs() < 1 / 60) return;
      setState(() => _t = n);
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
      painter: _TwinklePainter(bulbs: _bulbs, t: _t),
    );
  }
}

class _Bulb {
  const _Bulb({required this.x, required this.phase, required this.color});
  final double x;
  final double phase;
  final Color color;
}

class _TwinklePainter extends CustomPainter {
  _TwinklePainter({required this.bulbs, required this.t});

  final List<_Bulb> bulbs;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final y = 7.0;
    final wire = Paint()
      ..color = Colors.white.withValues(alpha: 0.18)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    if (bulbs.length >= 2) {
      final path = Path()
        ..moveTo(bulbs.first.x * size.width, y);
      for (var i = 1; i < bulbs.length; i++) {
        final x = bulbs[i].x * size.width;
        final dip = y + 3 * math.sin(i * 0.9);
        path.quadraticBezierTo(
          (bulbs[i - 1].x * size.width + x) / 2,
          dip + 4,
          x,
          dip,
        );
      }
      canvas.drawPath(path, wire);
    }
    for (final b in bulbs) {
      final pulse = 0.35 +
          0.65 * ((math.sin((_tPhase(b) ) * math.pi * 2) + 1) / 2);
      final cx = b.x * size.width;
      final cy = y + 2 * math.sin(b.x * 6);
      final glow = Paint()
        ..color = b.color.withValues(alpha: 0.2 + 0.45 * pulse)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
      canvas.drawCircle(Offset(cx, cy), 5 + 3 * pulse, glow);
      canvas.drawCircle(
        Offset(cx, cy),
        2.4,
        Paint()..color = Color.lerp(b.color, Colors.white, 0.35 * pulse)!,
      );
    }
  }

  double _tPhase(_Bulb b) => t * 0.7 + b.phase;

  @override
  bool shouldRepaint(covariant _TwinklePainter oldDelegate) =>
      oldDelegate.t != t;
}

class _SnowflakeField extends StatefulWidget {
  const _SnowflakeField({
    this.density = 18,
    this.depthLayers = 3,
  });

  final int density;
  final int depthLayers;

  @override
  State<_SnowflakeField> createState() => _SnowflakeFieldState();
}

class _SnowflakeFieldState extends State<_SnowflakeField>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  late final List<_Flake> _flakes;
  double _t = 0;

  @override
  void initState() {
    super.initState();
    final rng = math.Random(11);
    _flakes = List.generate(widget.density, (i) {
      final layer = i % widget.depthLayers;
      final depth = (layer + 1) / widget.depthLayers;
      return _Flake(
        x: rng.nextDouble(),
        y: rng.nextDouble(),
        size: (1.6 + rng.nextDouble() * 3.8) * depth,
        speed: (0.025 + rng.nextDouble() * 0.04) * (0.55 + 0.7 * depth),
        driftAmp: 0.012 + rng.nextDouble() * 0.025,
        driftFreq: 0.25 + rng.nextDouble() * 0.55,
        spin: (rng.nextDouble() - 0.5) * 0.55,
        depth: depth,
        crystal: depth > 0.55,
      );
    });
    _ticker = createTicker((e) {
      final n = e.inMicroseconds / 1e6;
      if ((n - _t).abs() < 1 / 60) return;
      setState(() => _t = n);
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
      painter: _SnowflakePainter(flakes: _flakes, t: _t),
    );
  }
}

class _Flake {
  const _Flake({
    required this.x,
    required this.y,
    required this.size,
    required this.speed,
    required this.driftAmp,
    required this.driftFreq,
    required this.spin,
    required this.depth,
    required this.crystal,
  });

  final double x;
  final double y;
  final double size;
  final double speed;
  final double driftAmp;
  final double driftFreq;
  final double spin;
  final double depth;
  final bool crystal;
}

class _SnowflakePainter extends CustomPainter {
  _SnowflakePainter({required this.flakes, required this.t});

  final List<_Flake> flakes;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    for (final f in flakes) {
      final yNorm = _mod1(f.y + t * f.speed);
      final sway = math.sin(t * f.driftFreq * math.pi * 2 + f.x * 10) *
          f.driftAmp;
      final xNorm = _mod1(f.x + sway);
      final pos = Offset(xNorm * size.width, yNorm * size.height);
      final alpha = 0.35 + 0.55 * f.depth;
      final paint = Paint()
        ..color = Colors.white.withValues(alpha: alpha)
        ..strokeWidth = 1.1 + 0.6 * f.depth
        ..strokeCap = StrokeCap.round
        ..style = f.crystal ? PaintingStyle.stroke : PaintingStyle.fill;

      if (!f.crystal) {
        canvas.drawCircle(pos, f.size, paint);
        continue;
      }
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(t * math.pi * 2 * f.spin);
      final arm = f.size;
      for (var i = 0; i < 3; i++) {
        canvas.drawLine(Offset(-arm, 0), Offset(arm, 0), paint);
        // branches
        canvas.drawLine(
          Offset(arm * 0.45, 0),
          Offset(arm * 0.7, -arm * 0.35),
          paint,
        );
        canvas.drawLine(
          Offset(arm * 0.45, 0),
          Offset(arm * 0.7, arm * 0.35),
          paint,
        );
        canvas.rotate(math.pi / 3);
      }
      canvas.drawCircle(
        Offset.zero,
        1.2,
        Paint()..color = Colors.white.withValues(alpha: alpha),
      );
      canvas.restore();
    }
  }

  double _mod1(double v) {
    final m = v % 1.0;
    return m < 0 ? m + 1 : m;
  }

  @override
  bool shouldRepaint(covariant _SnowflakePainter oldDelegate) =>
      oldDelegate.t != t;
}

class _ShimmerSweep extends StatefulWidget {
  const _ShimmerSweep({
    required this.colors,
    this.period = const Duration(seconds: 4),
  });

  final List<Color> colors;
  final Duration period;

  @override
  State<_ShimmerSweep> createState() => _ShimmerSweepState();
}

class _ShimmerSweepState extends State<_ShimmerSweep>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctl;

  @override
  void initState() {
    super.initState();
    _ctl = AnimationController(vsync: this, duration: widget.period)..repeat();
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
        final x = -1.2 + 2.4 * _ctl.value;
        return IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment(x - 0.35, -0.4),
                end: Alignment(x + 0.35, 0.4),
                colors: widget.colors,
              ),
            ),
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Birthday
// ---------------------------------------------------------------------------

class _BirthdayFx extends StatelessWidget {
  const _BirthdayFx({required this.dense});

  final bool dense;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        _FireworkShow(bursts: dense ? 2 : 3, sparksPerBurst: dense ? 14 : 20),
        _ConfettiRain(count: dense ? 10 : 16),
      ],
    );
  }
}

class _FireworkShow extends StatefulWidget {
  const _FireworkShow({
    this.bursts = 3,
    this.sparksPerBurst = 18,
  });

  final int bursts;
  final int sparksPerBurst;

  @override
  State<_FireworkShow> createState() => _FireworkShowState();
}

class _FireworkShowState extends State<_FireworkShow>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  late final List<_Burst> _bursts;
  double _t = 0;

  @override
  void initState() {
    super.initState();
    final rng = math.Random(33);
    const palette = [
      Color(0xFFFFB347),
      Color(0xFFFF6BCB),
      Color(0xFF7CFFB2),
      Color(0xFF6EC8FF),
      Color(0xFFFFE66D),
      Color(0xFFFF8A8A),
    ];
    _bursts = List.generate(widget.bursts, (b) {
      final ox = 0.2 + rng.nextDouble() * 0.6;
      final oy = 0.25 + rng.nextDouble() * 0.45;
      final phase = rng.nextDouble();
      final sparks = List.generate(widget.sparksPerBurst, (i) {
        return _Spark(
          angle: (i / widget.sparksPerBurst) * math.pi * 2 +
              rng.nextDouble() * 0.2,
          dist: 18 + rng.nextDouble() * 42,
          size: 1.6 + rng.nextDouble() * 2.4,
          color: palette[(b + i) % palette.length],
        );
      });
      return _Burst(ox: ox, oy: oy, phase: phase, period: 2.2 + rng.nextDouble(), sparks: sparks);
    });
    _ticker = createTicker((e) {
      final n = e.inMicroseconds / 1e6;
      if ((n - _t).abs() < 1 / 60) return;
      setState(() => _t = n);
    })..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _FireworkPainter(bursts: _bursts, t: _t));
  }
}

class _Burst {
  const _Burst({
    required this.ox,
    required this.oy,
    required this.phase,
    required this.period,
    required this.sparks,
  });

  final double ox;
  final double oy;
  final double phase;
  final double period;
  final List<_Spark> sparks;
}

class _Spark {
  const _Spark({
    required this.angle,
    required this.dist,
    required this.size,
    required this.color,
  });

  final double angle;
  final double dist;
  final double size;
  final Color color;
}

class _FireworkPainter extends CustomPainter {
  _FireworkPainter({required this.bursts, required this.t});

  final List<_Burst> bursts;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    for (final b in bursts) {
      final local = ((t / b.period) + b.phase) % 1.0;
      // hold then burst
      final life = local < 0.12
          ? 0.0
          : ((local - 0.12) / 0.88).clamp(0.0, 1.0);
      if (life <= 0) continue;
      final burst = Curves.easeOutCubic.transform(life);
      final fade = (1.0 - life);
      final ox = b.ox * size.width;
      final oy = b.oy * size.height;
      // core flash
      if (life < 0.25) {
        canvas.drawCircle(
          Offset(ox, oy),
          6 * (1 - life / 0.25),
          Paint()
            ..color = Colors.white.withValues(alpha: 0.55 * (1 - life / 0.25))
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
        );
      }
      for (final s in b.sparks) {
        final dx = math.cos(s.angle) * s.dist * burst;
        final dy = math.sin(s.angle) * s.dist * burst + 10 * life * life;
        final p = Offset(ox + dx, oy + dy);
        final paint = Paint()
          ..color = s.color.withValues(alpha: 0.15 + 0.75 * fade)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5);
        canvas.drawCircle(p, s.size * (0.7 + 0.5 * fade), paint);
        // trail
        canvas.drawLine(
          Offset(ox + dx * 0.7, oy + dy * 0.7),
          p,
          Paint()
            ..color = s.color.withValues(alpha: 0.25 * fade)
            ..strokeWidth = 1.2
            ..strokeCap = StrokeCap.round,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _FireworkPainter oldDelegate) =>
      oldDelegate.t != t;
}

class _ConfettiRain extends StatefulWidget {
  const _ConfettiRain({this.count = 14});

  final int count;

  @override
  State<_ConfettiRain> createState() => _ConfettiRainState();
}

class _ConfettiRainState extends State<_ConfettiRain>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  late final List<_Confetti> _bits;
  double _t = 0;

  @override
  void initState() {
    super.initState();
    final rng = math.Random(8);
    const palette = [
      Color(0xFFFF6BCB),
      Color(0xFFFFB347),
      Color(0xFF6EC8FF),
      Color(0xFF7CFFB2),
      Color(0xFFFFE66D),
    ];
    _bits = List.generate(widget.count, (i) {
      return _Confetti(
        x: rng.nextDouble(),
        y: rng.nextDouble(),
        w: 3 + rng.nextDouble() * 4,
        h: 5 + rng.nextDouble() * 6,
        speed: 0.04 + rng.nextDouble() * 0.07,
        spin: (rng.nextDouble() - 0.5) * 3,
        sway: 0.02 + rng.nextDouble() * 0.04,
        color: palette[i % palette.length],
      );
    });
    _ticker = createTicker((e) {
      final n = e.inMicroseconds / 1e6;
      if ((n - _t).abs() < 1 / 60) return;
      setState(() => _t = n);
    })..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _ConfettiPainter(bits: _bits, t: _t));
  }
}

class _Confetti {
  const _Confetti({
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    required this.speed,
    required this.spin,
    required this.sway,
    required this.color,
  });

  final double x;
  final double y;
  final double w;
  final double h;
  final double speed;
  final double spin;
  final double sway;
  final Color color;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter({required this.bits, required this.t});

  final List<_Confetti> bits;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    for (final c in bits) {
      final y = ((c.y + t * c.speed) % 1.0) * size.height;
      final x = ((c.x + math.sin(t * 1.3 + c.x * 8) * c.sway) % 1.0).abs() *
          size.width;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(t * c.spin);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: c.w, height: c.h),
          const Radius.circular(1.5),
        ),
        Paint()..color = c.color.withValues(alpha: 0.85),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.t != t;
}

// ---------------------------------------------------------------------------
// Valentine
// ---------------------------------------------------------------------------

class _ValentineFx extends StatelessWidget {
  const _ValentineFx({required this.dense});

  final bool dense;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const _ShimmerSweep(
          colors: [Color(0x00FF8AB5), Color(0x44FF8AB5), Color(0x00FF8AB5)],
          period: Duration(seconds: 4),
        ),
        _HeartField(count: dense ? 8 : 12),
      ],
    );
  }
}

class _HeartField extends StatefulWidget {
  const _HeartField({this.count = 10});

  final int count;

  @override
  State<_HeartField> createState() => _HeartFieldState();
}

class _HeartFieldState extends State<_HeartField>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  late final List<_Heart> _hearts;
  double _t = 0;

  @override
  void initState() {
    super.initState();
    final rng = math.Random(19);
    _hearts = List.generate(widget.count, (_) {
      return _Heart(
        x: rng.nextDouble(),
        y: rng.nextDouble(),
        size: 6 + rng.nextDouble() * 10,
        speed: 0.03 + rng.nextDouble() * 0.05,
        sway: 0.02 + rng.nextDouble() * 0.03,
        phase: rng.nextDouble(),
      );
    });
    _ticker = createTicker((e) {
      final n = e.inMicroseconds / 1e6;
      if ((n - _t).abs() < 1 / 60) return;
      setState(() => _t = n);
    })..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _HeartPainter(hearts: _hearts, t: _t));
  }
}

class _Heart {
  const _Heart({
    required this.x,
    required this.y,
    required this.size,
    required this.speed,
    required this.sway,
    required this.phase,
  });

  final double x;
  final double y;
  final double size;
  final double speed;
  final double sway;
  final double phase;
}

class _HeartPainter extends CustomPainter {
  _HeartPainter({required this.hearts, required this.t});

  final List<_Heart> hearts;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    for (final h in hearts) {
      // Monte vers le haut.
      final yNorm = 1.0 - (((1 - h.y) + t * h.speed) % 1.0);
      final xNorm = (h.x + math.sin(t * 1.1 + h.phase * 6) * h.sway) % 1.0;
      final x = (xNorm < 0 ? xNorm + 1 : xNorm) * size.width;
      final y = yNorm * size.height;
      final pulse = 0.75 +
          0.25 * math.sin((t * 2 + h.phase) * math.pi * 2);
      _drawHeart(
        canvas,
        Offset(x, y),
        h.size * pulse,
        const Color(0xFFFF8AB5).withValues(alpha: 0.55 + 0.25 * pulse),
      );
    }
  }

  void _drawHeart(Canvas canvas, Offset c, double s, Color color) {
    final path = Path();
    path.moveTo(c.dx, c.dy + s * 0.35);
    path.cubicTo(
      c.dx - s,
      c.dy - s * 0.15,
      c.dx - s * 0.9,
      c.dy - s,
      c.dx,
      c.dy - s * 0.45,
    );
    path.cubicTo(
      c.dx + s * 0.9,
      c.dy - s,
      c.dx + s,
      c.dy - s * 0.15,
      c.dx,
      c.dy + s * 0.35,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.8),
    );
  }

  @override
  bool shouldRepaint(covariant _HeartPainter oldDelegate) =>
      oldDelegate.t != t;
}

// ---------------------------------------------------------------------------
// Wedding
// ---------------------------------------------------------------------------

class _WeddingFx extends StatelessWidget {
  const _WeddingFx({required this.dense});

  final bool dense;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const _ShimmerSweep(
          colors: [Color(0x00F0D9B5), Color(0x55FFE7B0), Color(0x00F0D9B5)],
          period: Duration(seconds: 4),
        ),
        _GoldDust(count: dense ? 12 : 20),
      ],
    );
  }
}

class _GoldDust extends StatefulWidget {
  const _GoldDust({this.count = 16});

  final int count;

  @override
  State<_GoldDust> createState() => _GoldDustState();
}

class _GoldDustState extends State<_GoldDust>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  late final List<_Dust> _dust;
  double _t = 0;

  @override
  void initState() {
    super.initState();
    final rng = math.Random(27);
    _dust = List.generate(widget.count, (_) {
      return _Dust(
        x: rng.nextDouble(),
        y: rng.nextDouble(),
        size: 1.2 + rng.nextDouble() * 2.8,
        speed: 0.015 + rng.nextDouble() * 0.035,
        sway: 0.015 + rng.nextDouble() * 0.03,
        phase: rng.nextDouble(),
      );
    });
    _ticker = createTicker((e) {
      final n = e.inMicroseconds / 1e6;
      if ((n - _t).abs() < 1 / 60) return;
      setState(() => _t = n);
    })..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _DustPainter(dust: _dust, t: _t));
  }
}

class _Dust {
  const _Dust({
    required this.x,
    required this.y,
    required this.size,
    required this.speed,
    required this.sway,
    required this.phase,
  });

  final double x;
  final double y;
  final double size;
  final double speed;
  final double sway;
  final double phase;
}

class _DustPainter extends CustomPainter {
  _DustPainter({required this.dust, required this.t});

  final List<_Dust> dust;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    for (final d in dust) {
      final yNorm = 1.0 - (((1 - d.y) + t * d.speed) % 1.0);
      final xNorm = (d.x + math.sin(t * 0.9 + d.phase * 5) * d.sway) % 1.0;
      final x = (xNorm < 0 ? xNorm + 1 : xNorm) * size.width;
      final y = yNorm * size.height;
      final twinkle =
          0.4 + 0.6 * ((math.sin((t * 3 + d.phase) * math.pi * 2) + 1) / 2);
      final paint = Paint()
        ..color = const Color(0xFFFFE7B0).withValues(alpha: 0.25 + 0.55 * twinkle)
        ..maskFilter = ui.MaskFilter.blur(BlurStyle.normal, 1.5 + twinkle);
      canvas.drawCircle(Offset(x, y), d.size * (0.7 + 0.4 * twinkle), paint);
      // cross sparkle
      if (twinkle > 0.75) {
        final sp = Paint()
          ..color = Colors.white.withValues(alpha: 0.55 * twinkle)
          ..strokeWidth = 1
          ..strokeCap = StrokeCap.round;
        final r = d.size * 1.8;
        canvas.drawLine(Offset(x - r, y), Offset(x + r, y), sp);
        canvas.drawLine(Offset(x, y - r), Offset(x, y + r), sp);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DustPainter oldDelegate) =>
      oldDelegate.t != t;
}
