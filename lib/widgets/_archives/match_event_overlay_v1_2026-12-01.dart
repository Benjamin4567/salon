import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/ls_player_photos.dart';
import '../theme.dart';

enum MatchEventKind {
  yellowCard,
  redCard,
  substitution,
  kickoff,
  halfTime,
  secondHalf,
  fullTime,
}

extension MatchEventKindX on MatchEventKind {
  bool get isPhase =>
      this == MatchEventKind.kickoff ||
      this == MatchEventKind.halfTime ||
      this == MatchEventKind.secondHalf ||
      this == MatchEventKind.fullTime;
}

/// Overlay plein écran pour carton / changement / phases de match (LS).
class MatchEventOverlay extends StatefulWidget {
  const MatchEventOverlay({
    super.key,
    required this.kind,
    required this.playerPrimary,
    this.playerSecondary,
    this.teamName,
    this.minute,
    this.detail,
    this.scoreLabel,
    this.onDone,
  });

  final MatchEventKind kind;
  /// Joueur carton, ou joueur qui **entre** (changement), ou adversaire (phase).
  final String playerPrimary;
  /// Joueur qui **sort** (changement uniquement).
  final String? playerSecondary;
  final String? teamName;
  final String? minute;
  final String? detail;
  /// Score affiché pour les phases (mi-temps / fin).
  final String? scoreLabel;
  final VoidCallback? onDone;

  @override
  State<MatchEventOverlay> createState() => _MatchEventOverlayState();
}

class _MatchEventOverlayState extends State<MatchEventOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _flash;
  late final AnimationController _main;
  late final AnimationController _pulse;
  late final AnimationController _exit;
  ImageProvider? _photoPrimary;
  ImageProvider? _photoSecondary;

  @override
  void initState() {
    super.initState();
    _flash = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _main = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _exit = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _photoPrimary = LsPlayerPhotos.resolve(widget.playerPrimary);
    _photoSecondary = LsPlayerPhotos.resolve(widget.playerSecondary);
    _run();
  }

  Future<void> _run() async {
    await _flash.forward();
    unawaited(_main.forward());
    final hold = switch (widget.kind) {
      MatchEventKind.substitution => 4200,
      MatchEventKind.kickoff ||
      MatchEventKind.halfTime ||
      MatchEventKind.secondHalf ||
      MatchEventKind.fullTime =>
        5200,
      _ => 4800,
    };
    await Future<void>.delayed(Duration(milliseconds: hold));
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

  double _o(double v) => v.clamp(0.0, 1.0);

  Color get _accent {
    switch (widget.kind) {
      case MatchEventKind.yellowCard:
        return const Color(0xFFFFD400);
      case MatchEventKind.redCard:
        return const Color(0xFFE53935);
      case MatchEventKind.substitution:
        return const Color(0xFF4CAF7A);
      case MatchEventKind.kickoff:
        return const Color(0xFF5B9BD5);
      case MatchEventKind.halfTime:
        return const Color(0xFFE8A838);
      case MatchEventKind.secondHalf:
        return const Color(0xFF6EC6FF);
      case MatchEventKind.fullTime:
        return const Color(0xFFC9A227);
    }
  }

  Color get _accentSoft {
    switch (widget.kind) {
      case MatchEventKind.yellowCard:
        return const Color(0xFFFFF3A0);
      case MatchEventKind.redCard:
        return const Color(0xFFFF8A80);
      case MatchEventKind.substitution:
        return const Color(0xFFA5D6A7);
      case MatchEventKind.kickoff:
        return const Color(0xFFB3D4F0);
      case MatchEventKind.halfTime:
        return const Color(0xFFFFE0A3);
      case MatchEventKind.secondHalf:
        return const Color(0xFFC5E7FF);
      case MatchEventKind.fullTime:
        return const Color(0xFFE8D48B);
    }
  }

  String get _title {
    switch (widget.kind) {
      case MatchEventKind.yellowCard:
        return 'CARTON JAUNE';
      case MatchEventKind.redCard:
        return 'CARTON ROUGE';
      case MatchEventKind.substitution:
        return 'CHANGEMENT';
      case MatchEventKind.kickoff:
        return 'COUP D\'ENVOI';
      case MatchEventKind.halfTime:
        return 'MI-TEMPS';
      case MatchEventKind.secondHalf:
        return 'REPRISE';
      case MatchEventKind.fullTime:
        return 'FIN DU MATCH';
    }
  }

  IconData get _phaseIcon {
    switch (widget.kind) {
      case MatchEventKind.kickoff:
        return Icons.sports_soccer;
      case MatchEventKind.halfTime:
        return Icons.pause_circle_filled_rounded;
      case MatchEventKind.secondHalf:
        return Icons.play_circle_filled_rounded;
      case MatchEventKind.fullTime:
        return Icons.emoji_events_rounded;
      default:
        return Icons.sports_soccer;
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final minute = (widget.minute ?? '').trim();
    final team = (widget.teamName ?? '').trim();
    final detail = (widget.detail ?? '').trim();
    final off = (widget.playerSecondary ?? '').trim();
    final score = (widget.scoreLabel ?? '').trim();
    final isPhase = widget.kind.isPhase;

    return AnimatedBuilder(
      animation: Listenable.merge([_flash, _main, _pulse, _exit]),
      builder: (context, _) {
        final exitT = Curves.easeInCubic.transform(_exit.value);
        final flashT = Curves.easeOut.transform(_flash.value);
        final mainT =
            Curves.easeOutCubic.transform(_main.value.clamp(0.0, 1.0));
        final pulse = 0.96 + _pulse.value * 0.05;

        final scale = TweenSequence<double>([
          TweenSequenceItem(tween: Tween(begin: 0.2, end: 1.12), weight: 35),
          TweenSequenceItem(tween: Tween(begin: 1.12, end: 0.96), weight: 20),
          TweenSequenceItem(tween: Tween(begin: 0.96, end: 1.0), weight: 45),
        ]).transform(mainT);

        final opacity = _o(
          TweenSequence<double>([
            TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 22),
            TweenSequenceItem(tween: ConstantTween(1.0), weight: 78),
          ]).transform(mainT),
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
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(0, -0.1),
                        radius: 1.2,
                        colors: [
                          _accent.withValues(alpha: 0.55),
                          Colors.black.withValues(alpha: 0.92),
                          Colors.black,
                        ],
                        stops: const [0.0, 0.5, 1.0],
                      ),
                    ),
                  ),
                  Opacity(
                    opacity: _o((1.0 - flashT) *
                        (widget.kind == MatchEventKind.yellowCard
                            ? 0.75
                            : 0.55)),
                    child: ColoredBox(color: _accentSoft),
                  ),
                  CustomPaint(
                    painter: _EventBurstPainter(
                      progress: mainT,
                      color: _accent,
                      soft: _accentSoft,
                      seed: widget.kind.index * 13 + 7,
                    ),
                  ),
                  Center(
                    child: Transform.scale(
                      scale: scale * pulse,
                      child: Opacity(
                        opacity: opacity,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              isPhase ? 'LAUSANNE-SPORT' : 'SUPER LEAGUE',
                              style: TextStyle(
                                fontFamily: SalonTheme.uiFont,
                                color: Colors.white.withValues(alpha: 0.5),
                                fontSize: 13,
                                letterSpacing: 4.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 18),
                            if (isPhase)
                              Container(
                                width: size.shortestSide * 0.28,
                                height: size.shortestSide * 0.28,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: _accent.withValues(alpha: 0.18),
                                  border: Border.all(
                                    color: _accent.withValues(alpha: 0.85),
                                    width: 3,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: _accent.withValues(alpha: 0.45),
                                      blurRadius: 36,
                                      spreadRadius: 2,
                                    ),
                                  ],
                                ),
                                child: Icon(
                                  _phaseIcon,
                                  color: _accentSoft,
                                  size: size.shortestSide * 0.14,
                                ),
                              )
                            else if (widget.kind == MatchEventKind.substitution)
                              _SubWithPhotos(
                                accent: _accent,
                                size: size,
                                photoOn: _photoPrimary,
                                photoOff: _photoSecondary,
                              )
                            else
                              _CardWithPhoto(
                                color: _accent,
                                soft: _accentSoft,
                                red: widget.kind == MatchEventKind.redCard,
                                size: size.shortestSide * 0.28,
                                photo: _photoPrimary,
                              ),
                            const SizedBox(height: 22),
                            Text(
                              _title,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: SalonTheme.displayFont,
                                fontFamilyFallback: SalonTheme.fontFallbacks,
                                color: Colors.white,
                                fontSize: (size.shortestSide * 0.075)
                                    .clamp(28.0, 48.0),
                                fontWeight: FontWeight.w700,
                                letterSpacing: 3,
                                shadows: [
                                  Shadow(
                                    color: _accent.withValues(alpha: 0.85),
                                    blurRadius: 28,
                                  ),
                                ],
                              ),
                            ),
                            if (!isPhase && minute.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                "$minute'",
                                style: TextStyle(
                                  fontFamily: SalonTheme.displayFont,
                                  color: _accentSoft,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                            if (isPhase && score.isNotEmpty) ...[
                              const SizedBox(height: 14),
                              Text(
                                score,
                                style: TextStyle(
                                  fontFamily: SalonTheme.displayFont,
                                  color: _accentSoft,
                                  fontSize: (size.shortestSide * 0.1)
                                      .clamp(36.0, 64.0),
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 2,
                                ),
                              ),
                            ],
                            const SizedBox(height: 18),
                            if (isPhase) ...[
                              if (widget.playerPrimary.trim().isNotEmpty)
                                Text(
                                  'vs ${widget.playerPrimary}'.toUpperCase(),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: SalonTheme.displayFont,
                                    fontFamilyFallback:
                                        SalonTheme.fontFallbacks,
                                    color: Colors.white,
                                    fontSize: 28,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 1.2,
                                  ),
                                ),
                            ] else if (widget.kind ==
                                MatchEventKind.substitution) ...[
                              _PlayerLine(
                                label: 'ENTRE',
                                name: widget.playerPrimary,
                                accent: SalonTheme.on,
                              ),
                              const SizedBox(height: 10),
                              if (off.isNotEmpty)
                                _PlayerLine(
                                  label: 'SORT',
                                  name: off,
                                  accent: const Color(0xFFFF8A80),
                                ),
                            ] else
                              Text(
                                widget.playerPrimary.toUpperCase(),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: SalonTheme.displayFont,
                                  fontFamilyFallback: SalonTheme.fontFallbacks,
                                  color: Colors.white,
                                  fontSize: 36,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 1.5,
                                  shadows: [
                                    Shadow(
                                      color: _accent.withValues(alpha: 0.7),
                                      blurRadius: 18,
                                    ),
                                  ],
                                ),
                              ),
                            if (team.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Text(
                                team,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: SalonTheme.uiFont,
                                  color: Colors.white.withValues(alpha: 0.65),
                                  fontSize: 16,
                                  letterSpacing: 1.2,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            if (detail.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                detail,
                                style: TextStyle(
                                  fontFamily: SalonTheme.uiFont,
                                  color: Colors.white.withValues(alpha: 0.4),
                                  fontSize: 13,
                                ),
                              ),
                            ],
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

class _CardWithPhoto extends StatelessWidget {
  const _CardWithPhoto({
    required this.color,
    required this.soft,
    required this.red,
    required this.size,
    this.photo,
  });

  final Color color;
  final Color soft;
  final bool red;
  final double size;
  final ImageProvider? photo;

  @override
  Widget build(BuildContext context) {
    final cardW = size * 0.72;
    final cardH = size;
    final portraitH = size * 1.15;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (photo != null) ...[
          _EventPortrait(photo: photo!, height: portraitH, accent: color),
          const SizedBox(width: 18),
        ],
        Container(
          width: cardW,
          height: cardH,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [soft, color],
            ),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.35),
              width: 2,
            ),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.65),
                blurRadius: 36,
                spreadRadius: 4,
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.45),
                blurRadius: 24,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Center(
            child: Icon(
              red ? Icons.gavel_rounded : Icons.warning_amber_rounded,
              color: red ? Colors.white : Colors.black87,
              size: size * 0.38,
            ),
          ),
        ),
      ],
    );
  }
}

class _SubWithPhotos extends StatelessWidget {
  const _SubWithPhotos({
    required this.accent,
    required this.size,
    this.photoOn,
    this.photoOff,
  });

  final Color accent;
  final Size size;
  final ImageProvider? photoOn;
  final ImageProvider? photoOff;

  @override
  Widget build(BuildContext context) {
    final s = (size.shortestSide * 0.16).clamp(56.0, 88.0);
    final ph = (size.shortestSide * 0.32).clamp(120.0, 180.0);
    if (photoOn == null && photoOff == null) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _RoundIcon(
            icon: Icons.arrow_upward_rounded,
            color: SalonTheme.on,
            size: s,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Icon(
              Icons.swap_vert_rounded,
              color: accent.withValues(alpha: 0.9),
              size: s * 0.7,
            ),
          ),
          _RoundIcon(
            icon: Icons.arrow_downward_rounded,
            color: const Color(0xFFFF8A80),
            size: s,
          ),
        ],
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Column(
          children: [
            if (photoOn != null)
              _EventPortrait(
                photo: photoOn!,
                height: ph,
                accent: SalonTheme.on,
              )
            else
              _RoundIcon(
                icon: Icons.arrow_upward_rounded,
                color: SalonTheme.on,
                size: s,
              ),
            const SizedBox(height: 6),
            Icon(Icons.arrow_upward_rounded, color: SalonTheme.on, size: 22),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Icon(
            Icons.swap_vert_rounded,
            color: accent.withValues(alpha: 0.9),
            size: s * 0.7,
          ),
        ),
        Column(
          children: [
            if (photoOff != null)
              _EventPortrait(
                photo: photoOff!,
                height: ph,
                accent: const Color(0xFFFF8A80),
              )
            else
              _RoundIcon(
                icon: Icons.arrow_downward_rounded,
                color: const Color(0xFFFF8A80),
                size: s,
              ),
            const SizedBox(height: 6),
            const Icon(
              Icons.arrow_downward_rounded,
              color: Color(0xFFFF8A80),
              size: 22,
            ),
          ],
        ),
      ],
    );
  }
}

class _EventPortrait extends StatelessWidget {
  const _EventPortrait({
    required this.photo,
    required this.height,
    required this.accent,
  });

  final ImageProvider photo;
  final double height;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.45),
            blurRadius: 24,
            spreadRadius: 1,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Image(
          image: photo,
          fit: BoxFit.contain,
          height: height,
          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
        ),
      ),
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({
    required this.icon,
    required this.color,
    required this.size,
  });

  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.18),
        border: Border.all(color: color.withValues(alpha: 0.7), width: 2),
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 20),
        ],
      ),
      child: Icon(icon, color: color, size: size * 0.48),
    );
  }
}

class _PlayerLine extends StatelessWidget {
  const _PlayerLine({
    required this.label,
    required this.name,
    required this.accent,
  });

  final String label;
  final String name;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            fontFamily: SalonTheme.uiFont,
            color: accent.withValues(alpha: 0.85),
            fontSize: 12,
            letterSpacing: 3.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          name.toUpperCase(),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: SalonTheme.displayFont,
            fontFamilyFallback: SalonTheme.fontFallbacks,
            color: Colors.white,
            fontSize: 30,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.2,
          ),
        ),
      ],
    );
  }
}

class _EventBurstPainter extends CustomPainter {
  _EventBurstPainter({
    required this.progress,
    required this.color,
    required this.soft,
    required this.seed,
  });

  final double progress;
  final Color color;
  final Color soft;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.02) return;
    final center = Offset(size.width / 2, size.height / 2 - 30);
    final rnd = math.Random(seed);
    final t = Curves.easeOutCubic.transform(progress.clamp(0.0, 1.0));
    for (var i = 0; i < 36; i++) {
      final angle = rnd.nextDouble() * math.pi * 2;
      final dist = (36 + rnd.nextDouble() * 240) * t;
      final len = 8 + rnd.nextDouble() * 28;
      final p1 = center + Offset(math.cos(angle), math.sin(angle)) * dist;
      final p2 =
          p1 + Offset(math.cos(angle), math.sin(angle)) * (len * (0.4 + t));
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = (i.isEven ? color : soft).withValues(
            alpha: (1 - t * 0.7) * (0.35 + rnd.nextDouble() * 0.5),
          )
          ..strokeWidth = 1.5 + rnd.nextDouble() * 2.2
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _EventBurstPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
