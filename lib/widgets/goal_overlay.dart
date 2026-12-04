import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/fribourg_player_photos.dart';
import '../services/hockey_service.dart';
import '../services/ls_player_photos.dart';
import '../services/team_logo_cache.dart';
import '../theme.dart';

enum GoalTeam { ls, fribourg }

/// Overlay plein écran « GOAL » — LS (foot) ou Fribourg (hockey).
///
/// Archives :
/// - v1 : `lib/widgets/_archives/goal_overlay_v1_2026-11-27.dart`
/// - v2 : `lib/widgets/_archives/goal_overlay_v2_2026-12-01.dart`
///
/// GOAL long (~10 s) : fond logos club + feux d’artifice (LS et Fribourg).
class GoalOverlay extends StatefulWidget {
  const GoalOverlay({
    super.key,
    required this.team,
    required this.scoreLabel,
    this.subtitle,
    this.scorerName,
    this.teamName,
    this.logoUrl,
    this.onDone,
  });

  final GoalTeam team;
  final String scoreLabel;
  final String? subtitle;
  final String? scorerName;
  final String? teamName;
  final String? logoUrl;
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
  late final AnimationController _fire;
  late final AnimationController _shake;
  late final AnimationController _fw;
  ImageProvider? _logo;
  ImageProvider? _playerPhoto;


  @override
  void initState() {
    super.initState();
    _flash = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    );
    _main = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4200),
    );
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    )..repeat(reverse: true);
    _exit = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _fire = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
    _shake = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _fw = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();
    if (widget.team == GoalTeam.fribourg) {
      _playerPhoto = FribourgPlayerPhotos.resolve(widget.scorerName);
    } else {
      _playerPhoto = LsPlayerPhotos.resolve(widget.scorerName);
    }
    // Charge le logo d’abord (fond wallpaper) puis lance l’anim — LS + Fribourg.
    unawaited(_boot());
  }

  Future<void> _boot() async {
    await _loadLogo();
    if (!mounted) return;
    await _run();
  }

  Future<void> _loadLogo() async {
    try {
      final name = (widget.teamName ?? '').trim().isNotEmpty
          ? widget.teamName!.trim()
          : (widget.team == GoalTeam.ls
              ? 'FC Lausanne-Sport'
              : 'Fribourg-Gottéron');
      var remote = (widget.logoUrl ?? '').trim();
      if (remote.isEmpty && widget.team == GoalTeam.fribourg) {
        remote = HockeyService.logoUrlFor(
          name: 'Fribourg-Gottéron',
          shortName: 'FRI',
        );
      }
      ImageProvider? img = await TeamLogoCache.resolve(
        teamName: name,
        remoteUrl: remote.isEmpty ? null : remote,
      );
      // Secours Fribourg : asset bundlé `fribourg.png` / `fribourg-gotteron.png`.
      if (img == null && widget.team == GoalTeam.fribourg) {
        img = await TeamLogoCache.resolve(
          teamName: 'fribourg',
          remoteUrl: remote.isEmpty ? null : remote,
        );
      }
      if (!mounted) return;
      setState(() => _logo = img);
    } catch (_) {
      // Logo optionnel — ne jamais planter l’overlay.
    }
  }

  Future<void> _run() async {
    unawaited(_shake.forward());
    await _flash.forward();
    unawaited(_main.forward());
    // ~10 s très animé (LS + Fribourg, même style).
    await Future<void>.delayed(const Duration(milliseconds: 10000));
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
    _fire.dispose();
    _shake.dispose();
    _fw.dispose();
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

  double _o(double v) => v.clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final scorer = (widget.scorerName ?? '').trim();
    final goalFont = (size.shortestSide * 0.28).clamp(96.0, 168.0);

    return AnimatedBuilder(
      animation: Listenable.merge(
        [_flash, _main, _pulse, _exit, _fire, _shake, _fw],
      ),
      builder: (context, _) {
        final exitT = Curves.easeInCubic.transform(_exit.value);
        final flashT = Curves.easeOut.transform(_flash.value);
        final mainT =
            Curves.easeOutCubic.transform(_main.value.clamp(0.0, 1.0));
        final pulse = 0.94 + _pulse.value * 0.07;
        final shakeT = Curves.easeOut.transform(_shake.value);
        const shakeAmp = 14.0;
        final shakeX =
            math.sin(shakeT * math.pi * 16) * (1 - shakeT) * shakeAmp;
        final shakeY =
            math.cos(shakeT * math.pi * 12) * (1 - shakeT) * (shakeAmp * 0.65);

        final goalScale = TweenSequence<double>([
          TweenSequenceItem(tween: Tween(begin: 0.08, end: 1.22), weight: 30),
          TweenSequenceItem(tween: Tween(begin: 1.22, end: 0.93), weight: 22),
          TweenSequenceItem(tween: Tween(begin: 0.93, end: 1.0), weight: 48),
        ]).transform(mainT);

        final goalOpacity = _o(
          TweenSequence<double>([
            TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 20),
            TweenSequenceItem(tween: ConstantTween(1.0), weight: 80),
          ]).transform(mainT),
        );

        final ringT = Curves.easeOutQuart.transform(
          ((mainT - 0.04) / 0.75).clamp(0.0, 1.0),
        );

        // Pas easeOutBack ici : overshoot > 1 plantait Opacity (écran rouge).
        final logoT = Curves.easeOutCubic.transform(
          ((mainT - 0.06) / 0.4).clamp(0.0, 1.0),
        );

        final sweepT = Curves.easeInOut.transform(
          ((mainT - 0.15) / 0.7).clamp(0.0, 1.0),
        );

        return Opacity(
          opacity: _o(1.0 - exitT),
          child: Material(
            color: Colors.black,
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
                  // Fond full-bleed
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment(shakeX / 80, -0.2 + shakeY / 100),
                        radius: 1.25,
                        colors: [
                          _primary.withValues(alpha: 0.72),
                          _secondary.withValues(alpha: 0.22),
                          Colors.black,
                        ],
                        stops: const [0.0, 0.42, 1.0],
                      ),
                    ),
                  ),
                  // Voile diagonal animé
                  Opacity(
                    opacity: _o(0.18 + sweepT * 0.22),
                    child: Transform.rotate(
                      angle: -0.35 + sweepT * 0.15,
                      child: Align(
                        alignment: Alignment( -1.2 + sweepT * 2.4, 0),
                        child: Container(
                          width: size.width * 0.55,
                          height: size.height * 1.4,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                              colors: [
                                Colors.transparent,
                                Colors.white.withValues(alpha: 0.18),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Flash blanc initial (court)
                  Opacity(
                    opacity: _o((1.0 - flashT) * 1.0),
                    child: ColoredBox(
                      color: Color.lerp(Colors.white, _secondary, 0.15)!,
                    ),
                  ),
                  // Mur de petits logos club (LS ou Fribourg)
                  if (_logo != null)
                    Positioned.fill(
                      child: Opacity(
                        opacity: _o(0.22 + mainT * 0.28),
                        child: _TeamLogoWallpaper(
                          logo: _logo!,
                          phase: _fw.value,
                          pulse: _pulse.value,
                        ),
                      ),
                    ),
                  // Dragon Fribourg (en plus du fond logos)
                  if (widget.team == GoalTeam.fribourg)
                    Positioned.fill(
                      child: Opacity(
                        opacity: _o(0.45 + mainT * 0.35),
                        child: CustomPaint(
                          painter: _DragonFirePainter(
                            progress: mainT,
                            firePhase: _fire.value,
                            gold: _primary,
                            ember: _secondary,
                          ),
                        ),
                      ),
                    ),
                  // Anneaux
                  ...List.generate(7, (i) {
                    final delay = i * 0.07;
                    final t = ((ringT - delay) / (1 - delay)).clamp(0.0, 1.0);
                    final r = 50.0 + t * (size.shortestSide * 0.95);
                    return Center(
                      child: Opacity(
                        opacity: _o((1.0 - t) * 0.7),
                        child: Container(
                          width: r * 2,
                          height: r * 2,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Color.lerp(
                                    Colors.white,
                                    _secondary,
                                    i / 7,
                                  )!
                                  .withValues(alpha: 0.75),
                              width: 3.5 - i * 0.35,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                  // Particules / confettis
                  CustomPaint(
                    painter: _GoalBurstPainter(
                      progress: mainT,
                      primary: _primary,
                      secondary: _secondary,
                      seed: widget.team == GoalTeam.ls ? 17 : 41,
                      density: 96,
                    ),
                  ),
                  // Feux d’artifice en boucle
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _FireworksPainter(
                        phase: _fw.value,
                        progress: mainT,
                        primary: _primary,
                        secondary: _secondary,
                      ),
                    ),
                  ),
                  // Contenu central (avec léger shake)
                  Transform.translate(
                    offset: Offset(shakeX, shakeY),
                    child: Center(
                      child: Transform.scale(
                        scale: goalScale * pulse * (1.0 + exitT * 0.1),
                        child: Opacity(
                          opacity: goalOpacity,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _sportHint,
                                  style: TextStyle(
                                    fontFamily: SalonTheme.uiFont,
                                    fontFamilyFallback:
                                        SalonTheme.fontFallbacks,
                                    color: Colors.white.withValues(alpha: 0.55),
                                    fontSize: 15,
                                    letterSpacing: 5.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Opacity(
                                  opacity: _o(logoT),
                                  child: Transform.scale(
                                    scale: 0.75 + logoT * 0.25,
                                    child: _playerPhoto != null
                                        ? _PlayerPortrait(
                                            photo: _playerPhoto!,
                                            // Pas de logo sur la carte : logos en fond.
                                            logo: null,
                                            primary: _primary,
                                            secondary: _secondary,
                                          )
                                        : _TeamBadge(
                                            logo: _logo,
                                            team: widget.team,
                                            primary: _primary,
                                            secondary: _secondary,
                                            size: 108,
                                          ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                // GOAL géant — glow via double Text (pas ImageFiltered)
                                Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    Text(
                                      'GOAL',
                                      style: TextStyle(
                                        fontFamily: SalonTheme.displayFont,
                                        fontFamilyFallback:
                                            SalonTheme.fontFallbacks,
                                        fontSize: goalFont,
                                        fontWeight: FontWeight.w800,
                                        height: 0.88,
                                        letterSpacing: 10,
                                        color: _secondary.withValues(alpha: 0.35),
                                      ),
                                    ),
                                    Transform.translate(
                                      offset: const Offset(0, 3),
                                      child: Text(
                                        'GOAL',
                                        style: TextStyle(
                                          fontFamily: SalonTheme.displayFont,
                                          fontFamilyFallback:
                                              SalonTheme.fontFallbacks,
                                          fontSize: goalFont,
                                          fontWeight: FontWeight.w800,
                                          height: 0.88,
                                          letterSpacing: 10,
                                          color: _primary.withValues(alpha: 0.45),
                                        ),
                                      ),
                                    ),
                                    Text(
                                      'GOAL',
                                      style: TextStyle(
                                        fontFamily: SalonTheme.displayFont,
                                        fontFamilyFallback:
                                            SalonTheme.fontFallbacks,
                                        fontSize: goalFont,
                                        fontWeight: FontWeight.w800,
                                        height: 0.88,
                                        letterSpacing: 10,
                                        color: Colors.white,
                                        shadows: [
                                          Shadow(
                                            color:
                                                _primary.withValues(alpha: 0.95),
                                            blurRadius: 36,
                                          ),
                                          Shadow(
                                            color: _secondary.withValues(
                                              alpha: 0.8,
                                            ),
                                            blurRadius: 64,
                                            offset: const Offset(0, 10),
                                          ),
                                          const Shadow(
                                            color: Colors.black54,
                                            blurRadius: 20,
                                            offset: Offset(0, 8),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  _teamLabel,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: SalonTheme.uiFont,
                                    fontFamilyFallback:
                                        SalonTheme.fontFallbacks,
                                    color: Colors.white.withValues(alpha: 0.95),
                                    fontSize: 22,
                                    letterSpacing: 3.8,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (scorer.isNotEmpty) ...[
                                  const SizedBox(height: 14),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 22,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(14),
                                      color: Colors.black.withValues(alpha: 0.4),
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: 0.18,
                                        ),
                                      ),
                                    ),
                                    child: Column(
                                      children: [
                                        Text(
                                          scorer.toUpperCase(),
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontFamily: SalonTheme.displayFont,
                                            fontFamilyFallback:
                                                SalonTheme.fontFallbacks,
                                            color: Colors.white,
                                            fontSize: 32,
                                            fontWeight: FontWeight.w600,
                                            letterSpacing: 1.6,
                                            shadows: [
                                              Shadow(
                                                color: _primary
                                                    .withValues(alpha: 0.85),
                                                blurRadius: 18,
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'BUTEUR',
                                          style: TextStyle(
                                            fontFamily: SalonTheme.uiFont,
                                            color: Colors.white
                                                .withValues(alpha: 0.45),
                                            fontSize: 11,
                                            letterSpacing: 4,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ] else if ((widget.subtitle ?? '')
                                    .trim()
                                    .isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    widget.subtitle!.trim(),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontFamily: SalonTheme.uiFont,
                                      color:
                                          Colors.white.withValues(alpha: 0.55),
                                      fontSize: 16,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 22),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 34,
                                    vertical: 14,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(999),
                                    color: Colors.black.withValues(alpha: 0.5),
                                    border: Border.all(
                                      color: Colors.white.withValues(alpha: 0.28),
                                      width: 1.4,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: _primary.withValues(alpha: 0.45),
                                        blurRadius: 28,
                                      ),
                                    ],
                                  ),
                                  child: Text(
                                    widget.scoreLabel,
                                    style: TextStyle(
                                      fontFamily: SalonTheme.displayFont,
                                      fontFamilyFallback:
                                          SalonTheme.fontFallbacks,
                                      fontSize: 42,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 3,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Vignette bords
                  IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          radius: 1.15,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.55),
                          ],
                          stops: const [0.55, 1.0],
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

class _PlayerPortrait extends StatelessWidget {
  const _PlayerPortrait({
    required this.photo,
    required this.primary,
    required this.secondary,
    this.logo,
  });

  final ImageProvider photo;
  final ImageProvider? logo;
  final Color primary;
  final Color secondary;

  @override
  Widget build(BuildContext context) {
    // Carte joueur — sans pastille logo (les logos LS sont en fond).
    const w = 188.0;
    const h = 236.0;
    return Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.42),
          width: 2.2,
        ),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.55),
            blurRadius: 36,
            spreadRadius: 2,
          ),
          BoxShadow(
            color: secondary.withValues(alpha: 0.28),
            blurRadius: 48,
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: Colors.black),
            Image(
              image: photo,
              fit: BoxFit.cover,
              alignment: const Alignment(0, -0.15),
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x00000000),
                    Color(0x66000000),
                  ],
                  stops: [0.62, 1.0],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Mur de petits logos club (rotations / opacités animées).
class _TeamLogoWallpaper extends StatelessWidget {
  const _TeamLogoWallpaper({
    required this.logo,
    required this.phase,
    required this.pulse,
  });

  final ImageProvider logo;
  final double phase;
  final double pulse;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    const cols = 7;
    const rows = 5;
    final cellW = size.width / cols;
    final cellH = size.height / rows;
    final logoSize = math.min(cellW, cellH) * 0.62;

    return IgnorePointer(
      child: Stack(
        children: [
          for (var r = 0; r < rows; r++)
            for (var c = 0; c < cols; c++)
              Builder(
                builder: (_) {
                  final i = r * cols + c;
                  final rnd = math.Random(i * 97 + 13);
                  final rot = (rnd.nextDouble() - 0.5) * 1.1 +
                      math.sin(phase * math.pi * 2 + i) * 0.12;
                  final driftX =
                      math.sin(phase * math.pi * 2 + i * 0.7) * 6;
                  final driftY =
                      math.cos(phase * math.pi * 2 + i * 0.55) * 5;
                  final opacity = (0.18 +
                          rnd.nextDouble() * 0.35 +
                          pulse * 0.08)
                      .clamp(0.12, 0.62);
                  return Positioned(
                    left: c * cellW + (cellW - logoSize) / 2 + driftX,
                    top: r * cellH + (cellH - logoSize) / 2 + driftY,
                    width: logoSize,
                    height: logoSize,
                    child: Opacity(
                      opacity: opacity,
                        child: Transform.rotate(
                        angle: rot,
                        child: Image(
                          image: logo,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) =>
                              const SizedBox.shrink(),
                        ),
                      ),
                    ),
                  );
                },
              ),
        ],
      ),
    );
  }
}

/// Feux d’artifice (plusieurs gerbes animées).
class _FireworksPainter extends CustomPainter {
  _FireworksPainter({
    required this.phase,
    required this.progress,
    required this.primary,
    required this.secondary,
  });

  final double phase;
  final double progress;
  final Color primary;
  final Color secondary;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress < 0.05) return;
    final rnd = math.Random(42);
    // 5 centres de gerbes qui « explosent » selon la phase.
    for (var burst = 0; burst < 5; burst++) {
      final local = ((phase + burst * 0.2) % 1.0);
      final explode = Curves.easeOut.transform(local.clamp(0.0, 1.0));
      final fade = (1.0 - local).clamp(0.0, 1.0);
      final cx = size.width * (0.15 + rnd.nextDouble() * 0.7);
      final cy = size.height * (0.18 + rnd.nextDouble() * 0.45);
      final center = Offset(cx, cy);
      final n = 28;
      for (var i = 0; i < n; i++) {
        final angle = (i / n) * math.pi * 2 + burst;
        final dist = explode * (40 + rnd.nextDouble() * 120);
        final p = center + Offset(math.cos(angle), math.sin(angle)) * dist;
        final color = (i.isEven ? primary : secondary).withValues(
          alpha: fade * (0.35 + rnd.nextDouble() * 0.55) * progress,
        );
        canvas.drawCircle(
          p,
          2.0 + rnd.nextDouble() * 3.5 * (1 - local * 0.5),
          Paint()..color = color,
        );
        if (i % 3 == 0) {
          canvas.drawCircle(
            p,
            1.2,
            Paint()..color = Colors.white.withValues(alpha: fade * 0.8),
          );
        }
      }
      // Flash central
      canvas.drawCircle(
        center,
        8 * (1 - local) * progress,
        Paint()
          ..color = Colors.white.withValues(alpha: fade * 0.45 * progress),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FireworksPainter oldDelegate) =>
      oldDelegate.phase != phase || oldDelegate.progress != progress;
}

class _TeamBadge extends StatelessWidget {
  const _TeamBadge({
    required this.logo,
    required this.team,
    required this.primary,
    required this.secondary,
    this.size = 88,
  });

  final ImageProvider? logo;
  final GoalTeam team;
  final Color primary;
  final Color secondary;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.12),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.black.withValues(alpha: 0.5),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.32),
          width: 2.5,
        ),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.55),
            blurRadius: 32,
            spreadRadius: 3,
          ),
          BoxShadow(
            color: secondary.withValues(alpha: 0.3),
            blurRadius: 48,
          ),
        ],
      ),
      child: logo != null
          ? Image(
              image: logo!,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => Icon(
                team == GoalTeam.ls
                    ? Icons.sports_soccer_rounded
                    : Icons.sports_hockey,
                color: Colors.white,
                size: size * 0.42,
              ),
            )
          : Icon(
              team == GoalTeam.ls
                  ? Icons.sports_soccer_rounded
                  : Icons.sports_hockey,
              color: Colors.white,
              size: size * 0.42,
            ),
    );
  }
}

class _DragonFirePainter extends CustomPainter {
  _DragonFirePainter({
    required this.progress,
    required this.firePhase,
    required this.gold,
    required this.ember,
  });

  final double progress;
  final double firePhase;
  final Color gold;
  final Color ember;

  @override
  void paint(Canvas canvas, Size size) {
    final t = Curves.easeOutCubic.transform(progress.clamp(0.0, 1.0));
    if (t <= 0.02) return;

    final origin = Offset(size.width * 0.14, size.height * 0.62);
    final head = Offset(size.width * 0.40, size.height * 0.40);

    final body = Path()
      ..moveTo(origin.dx - 50, origin.dy + 70)
      ..quadraticBezierTo(
        origin.dx - 20,
        origin.dy - 20,
        head.dx - 24,
        head.dy + 20,
      )
      ..quadraticBezierTo(
        head.dx + 14,
        head.dy + 48,
        origin.dx + 36,
        origin.dy + 80,
      )
      ..close();

    canvas.drawPath(
      body,
      Paint()
        ..shader = LinearGradient(
          colors: [
            gold.withValues(alpha: 0.6 * t),
            ember.withValues(alpha: 0.28 * t),
          ],
        ).createShader(Rect.fromPoints(origin, head)),
    );

    final headR = 32.0 + 8 * t;
    canvas.drawOval(
      Rect.fromCenter(center: head, width: headR * 2.2, height: headR * 1.6),
      Paint()..color = gold.withValues(alpha: 0.8 * t),
    );
    canvas.drawCircle(
      head + const Offset(12, -5),
      5,
      Paint()..color = ember.withValues(alpha: 0.98 * t),
    );
    final horn = Path()
      ..moveTo(head.dx - 8, head.dy - 20)
      ..lineTo(head.dx - 22, head.dy - 50)
      ..lineTo(head.dx + 6, head.dy - 16)
      ..close();
    canvas.drawPath(
      horn,
      Paint()..color = Colors.white.withValues(alpha: 0.6 * t),
    );

    final mouth = head + const Offset(32, 6);
    final breathLen = size.width * (0.28 + 0.2 * t);
    final phase = firePhase * math.pi * 2;
    for (var i = 0; i < 26; i++) {
      final p = i / 25;
      final wobble = math.sin(phase + i * 0.65) * (12 + 22 * p);
      final tip = mouth +
          Offset(
            breathLen * p,
            -10 * p + wobble * 0.4 - 8 * math.sin(phase * 1.4 + p * 5),
          );
      final radius = (22 - 17 * p) * (0.65 + 0.35 * math.sin(phase + i));
      final color = Color.lerp(const Color(0xFFFFF3B0), ember, p)!
          .withValues(alpha: (1.0 - p * 0.82) * t * 0.95);
      canvas.drawCircle(tip, radius, Paint()..color = color);
      if (i % 2 == 0) {
        canvas.drawCircle(
          tip + Offset(0, wobble * 0.15),
          radius * 0.4,
          Paint()..color = Colors.white.withValues(alpha: (1 - p) * 0.6 * t),
        );
      }
    }

    final wing = Path()
      ..moveTo(origin.dx + 8, origin.dy - 8)
      ..quadraticBezierTo(
        origin.dx - 40,
        origin.dy - 110,
        origin.dx + 70,
        origin.dy - 85,
      )
      ..quadraticBezierTo(
        origin.dx + 50,
        origin.dy - 25,
        origin.dx + 24,
        origin.dy + 4,
      )
      ..close();
    canvas.drawPath(
      wing,
      Paint()..color = ember.withValues(alpha: 0.32 * t),
    );
  }

  @override
  bool shouldRepaint(covariant _DragonFirePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.firePhase != firePhase;
}

class _GoalBurstPainter extends CustomPainter {
  _GoalBurstPainter({
    required this.progress,
    required this.primary,
    required this.secondary,
    required this.seed,
    this.density = 42,
  });

  final double progress;
  final Color primary;
  final Color secondary;
  final int seed;
  final int density;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.02) return;
    final center = Offset(size.width / 2, size.height / 2 - 24);
    final rnd = math.Random(seed);
    final t = Curves.easeOutCubic.transform(progress.clamp(0.0, 1.0));

    for (var i = 0; i < density; i++) {
      final angle = rnd.nextDouble() * math.pi * 2;
      final dist = (30 + rnd.nextDouble() * (size.shortestSide * 0.55)) * t;
      final len = 12 + rnd.nextDouble() * 42;
      final thick = 1.4 + rnd.nextDouble() * 2.8;
      final p1 = center + Offset(math.cos(angle), math.sin(angle)) * dist;
      final p2 = p1 +
          Offset(math.cos(angle), math.sin(angle)) * (len * (0.35 + t * 0.7));
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = (i.isEven ? primary : secondary).withValues(
            alpha: (1.0 - t * 0.7) * (0.4 + rnd.nextDouble() * 0.55),
          )
          ..strokeWidth = thick
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke,
      );
      if (i % 2 == 0) {
        canvas.drawCircle(
          p2,
          2.4 + rnd.nextDouble() * 3.2,
          Paint()
            ..color = Colors.white.withValues(alpha: (1 - t) * 0.75)
            ..style = PaintingStyle.fill,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GoalBurstPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
