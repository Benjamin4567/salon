import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme.dart';

enum GoalTeam { ls, fribourg }

/// Overlay plein écran « GOAL » — LS (foot) ou Fribourg (hockey).
class GoalOverlay extends StatefulWidget {
  const GoalOverlay({
    super.key,
    required this.team,
    required this.scoreLabel,
    this.subtitle,
    this.onDone,
  });

  final GoalTeam team;
  final String scoreLabel;
  final String? subtitle;
  final VoidCallback? onDone;

  @override
  State<GoalOverlay> createState() => _GoalOverlayState();
}

class _GoalOverlayState extends State<GoalOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _flash;
  late final AnimationController _main;
  late final AnimationController _pulse;
  late final AnimationController _exit;

  @override
  void initState() {
    super.initState();
    _flash = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _main = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _exit = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    );

    _run();
  }

  Future<void> _run() async {
    await _flash.forward();
    unawaited(_main.forward());
    await Future<void>.delayed(const Duration(milliseconds: 4800));
    if (!mounted) return;
    await _exit.forward();
    if (!mounted) return;
    widget.onDone?.call();
  }

  @override
  void dispose() {
    _flash.dispose();
    _main.dispose();
    _pulse.dispose();
    _exit.dispose();
    super.dispose();
  }

  Color get _primary => widget.team == GoalTeam.ls
      ? const Color(0xFF1B6BFF)
      : const Color(0xFFE8B84A);

  Color get _secondary => widget.team == GoalTeam.ls
      ? const Color(0xFF7EC8FF)
      : const Color(0xFFFF4D4D);

  String get _teamLabel =>
      widget.team == GoalTeam.ls ? 'LAUSANNE-SPORT' : 'FRIBOURG-GOTTÉRON';

  String get _sportHint =>
      widget.team == GoalTeam.ls ? 'SUPER LEAGUE' : 'NATIONAL LEAGUE';

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);

    return AnimatedBuilder(
      animation: Listenable.merge([_flash, _main, _pulse, _exit]),
      builder: (context, _) {
        final exitT = Curves.easeInCubic.transform(_exit.value);
        final flashT = Curves.easeOut.transform(_flash.value);
        final mainT = Curves.easeOutCubic.transform(_main.value.clamp(0.0, 1.0));
        final pulse = 0.92 + _pulse.value * 0.08;

        final goalScale = TweenSequence<double>([
          TweenSequenceItem(tween: Tween(begin: 0.15, end: 1.18), weight: 35),
          TweenSequenceItem(tween: Tween(begin: 1.18, end: 0.94), weight: 20),
          TweenSequenceItem(tween: Tween(begin: 0.94, end: 1.0), weight: 45),
        ]).transform(mainT);

        final goalOpacity = TweenSequence<double>([
          TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 25),
          TweenSequenceItem(tween: ConstantTween(1.0), weight: 75),
        ]).transform(mainT);

        final ringT = Curves.easeOutQuart.transform(
          ((mainT - 0.05) / 0.7).clamp(0.0, 1.0),
        );

        return Opacity(
          opacity: (1.0 - exitT).clamp(0.0, 1.0),
          child: Material(
            color: Colors.transparent,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () async {
                if (_exit.isAnimating || _exit.isCompleted) return;
                await _exit.forward();
                if (!mounted) return;
                widget.onDone?.call();
              },
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Fond sombre + teinte équipe
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(0, -0.15),
                        radius: 1.15,
                        colors: [
                          _primary.withValues(alpha: 0.55),
                          Colors.black.withValues(alpha: 0.92),
                          Colors.black,
                        ],
                        stops: const [0.0, 0.55, 1.0],
                      ),
                    ),
                  ),
                  // Flash blanc initial
                  Opacity(
                    opacity: (1.0 - flashT) * 0.85,
                    child: const ColoredBox(color: Colors.white),
                  ),
                  // Anneaux expansifs
                  ...List.generate(3, (i) {
                    final delay = i * 0.12;
                    final t = ((ringT - delay) / (1 - delay)).clamp(0.0, 1.0);
                    final r = 80.0 + t * (size.shortestSide * 0.72);
                    return Center(
                      child: Opacity(
                        opacity: (1.0 - t) * 0.55,
                        child: Container(
                          width: r * 2,
                          height: r * 2,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Color.lerp(
                                    Colors.white,
                                    _secondary,
                                    i / 3,
                                  )!
                                  .withValues(alpha: 0.7),
                              width: 3 - i * 0.5,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                  // Particules / streaks
                  CustomPaint(
                    painter: _GoalBurstPainter(
                      progress: mainT,
                      primary: _primary,
                      secondary: _secondary,
                      seed: widget.team == GoalTeam.ls ? 17 : 41,
                    ),
                  ),
                  // Contenu central
                  Center(
                    child: Transform.scale(
                      scale: goalScale * pulse * (1.0 + exitT * 0.08),
                      child: Opacity(
                        opacity: goalOpacity,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _sportHint,
                              style: TextStyle(
                                fontFamily: SalonTheme.uiFont,
                                fontFamilyFallback: SalonTheme.fontFallbacks,
                                color: Colors.white.withValues(alpha: 0.55),
                                fontSize: 14,
                                letterSpacing: 4.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Stack(
                              alignment: Alignment.center,
                              children: [
                                // Glow
                                ImageFiltered(
                                  imageFilter: ImageFilter.blur(
                                    sigmaX: 18,
                                    sigmaY: 18,
                                  ),
                                  child: Text(
                                    'GOAL',
                                    style: TextStyle(
                                      fontFamily: SalonTheme.displayFont,
                                      fontFamilyFallback:
                                          SalonTheme.fontFallbacks,
                                      fontSize: 132,
                                      fontWeight: FontWeight.w700,
                                      height: 0.9,
                                      letterSpacing: 8,
                                      color: _secondary.withValues(alpha: 0.7),
                                    ),
                                  ),
                                ),
                                Text(
                                  'GOAL',
                                  style: TextStyle(
                                    fontFamily: SalonTheme.displayFont,
                                    fontFamilyFallback:
                                        SalonTheme.fontFallbacks,
                                    fontSize: 132,
                                    fontWeight: FontWeight.w700,
                                    height: 0.9,
                                    letterSpacing: 8,
                                    color: Colors.white,
                                    shadows: [
                                      Shadow(
                                        color: _primary.withValues(alpha: 0.9),
                                        blurRadius: 28,
                                      ),
                                      Shadow(
                                        color: _secondary.withValues(alpha: 0.7),
                                        blurRadius: 48,
                                        offset: const Offset(0, 8),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            Text(
                              _teamLabel,
                              style: TextStyle(
                                fontFamily: SalonTheme.uiFont,
                                fontFamilyFallback: SalonTheme.fontFallbacks,
                                color: Colors.white.withValues(alpha: 0.92),
                                fontSize: 20,
                                letterSpacing: 3.2,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if ((widget.subtitle ?? '').trim().isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                widget.subtitle!.trim(),
                                style: TextStyle(
                                  fontFamily: SalonTheme.uiFont,
                                  color: Colors.white.withValues(alpha: 0.55),
                                  fontSize: 15,
                                ),
                              ),
                            ],
                            const SizedBox(height: 22),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 28,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                color: Colors.black.withValues(alpha: 0.45),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.22),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: _primary.withValues(alpha: 0.35),
                                    blurRadius: 24,
                                  ),
                                ],
                              ),
                              child: Text(
                                widget.scoreLabel,
                                style: TextStyle(
                                  fontFamily: SalonTheme.displayFont,
                                  fontFamilyFallback: SalonTheme.fontFallbacks,
                                  fontSize: 36,
                                  fontWeight: FontWeight.w500,
                                  letterSpacing: 2,
                                  color: Colors.white,
                                ),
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
          ),
        );
      },
    );
  }
}

class _GoalBurstPainter extends CustomPainter {
  _GoalBurstPainter({
    required this.progress,
    required this.primary,
    required this.secondary,
    required this.seed,
  });

  final double progress;
  final Color primary;
  final Color secondary;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.02) return;
    final center = Offset(size.width / 2, size.height / 2 - 20);
    final rnd = math.Random(seed);
    final t = Curves.easeOutCubic.transform(progress.clamp(0.0, 1.0));

    for (var i = 0; i < 42; i++) {
      final angle = rnd.nextDouble() * math.pi * 2;
      final dist = (40 + rnd.nextDouble() * 280) * t;
      final len = 10 + rnd.nextDouble() * 34;
      final thick = 1.2 + rnd.nextDouble() * 2.4;
      final p1 = center + Offset(math.cos(angle), math.sin(angle)) * dist;
      final p2 = p1 +
          Offset(math.cos(angle), math.sin(angle)) * (len * (0.4 + t * 0.6));
      final paint = Paint()
        ..color = (i.isEven ? primary : secondary).withValues(
          alpha: (1.0 - t * 0.75) * (0.35 + rnd.nextDouble() * 0.55),
        )
        ..strokeWidth = thick
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      canvas.drawLine(p1, p2, paint);

      if (i % 3 == 0) {
        canvas.drawCircle(
          p2,
          2.2 + rnd.nextDouble() * 2.5,
          Paint()
            ..color = Colors.white.withValues(alpha: (1 - t) * 0.7)
            ..style = PaintingStyle.fill,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GoalBurstPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
