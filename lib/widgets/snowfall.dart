import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Flocons qui tombent (léger, IgnorePointer).
class Snowfall extends StatefulWidget {
  const Snowfall({
    super.key,
    this.flakeCount = 56,
    this.opacity = 0.85,
  });

  final int flakeCount;
  final double opacity;

  @override
  State<Snowfall> createState() => _SnowfallState();
}

class _SnowfallState extends State<Snowfall>
    with SingleTickerProviderStateMixin {
  late final AnimationController _tick;
  late final List<_Flake> _flakes;
  final _rnd = math.Random(27);

  @override
  void initState() {
    super.initState();
    _flakes = List.generate(widget.flakeCount, (_) => _Flake.random(_rnd));
    _tick = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();
  }

  @override
  void dispose() {
    _tick.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _tick,
        builder: (context, _) {
          return CustomPaint(
            painter: _SnowPainter(
              flakes: _flakes,
              t: _tick.value,
              opacity: widget.opacity,
            ),
            child: const SizedBox.expand(),
          );
        },
      ),
    );
  }
}

class _Flake {
  _Flake({
    required this.x,
    required this.y,
    required this.size,
    required this.speed,
    required this.drift,
    required this.phase,
  });

  final double x;
  double y;
  final double size;
  final double speed;
  final double drift;
  final double phase;

  factory _Flake.random(math.Random rnd) {
    return _Flake(
      x: rnd.nextDouble(),
      y: rnd.nextDouble(),
      size: 1.6 + rnd.nextDouble() * 3.8,
      speed: 0.35 + rnd.nextDouble() * 0.75,
      drift: (rnd.nextDouble() - 0.5) * 0.35,
      phase: rnd.nextDouble() * math.pi * 2,
    );
  }
}

class _SnowPainter extends CustomPainter {
  _SnowPainter({
    required this.flakes,
    required this.t,
    required this.opacity,
  });

  final List<_Flake> flakes;
  final double t;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final paint = Paint()..style = PaintingStyle.fill;

    for (final f in flakes) {
      // Chute continue + balancement horizontal
      final fall = (f.y + t * f.speed) % 1.2;
      final y = fall * size.height - f.size * 2;
      final sway =
          math.sin(t * math.pi * 2 * 1.4 + f.phase) * f.drift * size.width;
      final x = (f.x * size.width + sway) % size.width;

      final depth = (f.size / 5.5).clamp(0.25, 1.0);
      paint.color = Colors.white.withValues(alpha: opacity * (0.35 + 0.55 * depth));
      canvas.drawCircle(Offset(x, y), f.size, paint);

      // Petit halo
      if (f.size > 3.2) {
        paint.color = Colors.white.withValues(alpha: opacity * 0.12 * depth);
        canvas.drawCircle(Offset(x, y), f.size * 1.8, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SnowPainter oldDelegate) =>
      oldDelegate.t != t || oldDelegate.opacity != opacity;
}
