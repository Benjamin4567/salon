import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/ls_player_photos.dart';
import '../services/team_logo_cache.dart';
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

/// Overlay carton / changement / phases (LS).
///
/// Archive : `lib/widgets/_archives/match_event_overlay_v1_2026-12-01.dart`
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
    this.homeLabel,
    this.awayLabel,
    this.homeLogoUrl,
    this.awayLogoUrl,
    this.onDone,
  });

  final MatchEventKind kind;
  final String playerPrimary;
  final String? playerSecondary;
  final String? teamName;
  final String? minute;
  final String? detail;
  final String? scoreLabel;
  final String? homeLabel;
  final String? awayLabel;
  final String? homeLogoUrl;
  final String? awayLogoUrl;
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
  late final AnimationController _cam;
  ImageProvider? _photoPrimary;
  ImageProvider? _photoSecondary;
  ImageProvider? _homeLogo;
  ImageProvider? _awayLogo;

  @override
  void initState() {
    super.initState();
    _flash = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
    _main = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _exit = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    );
    _cam = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    if (!widget.kind.isPhase) {
      _photoPrimary = LsPlayerPhotos.resolve(widget.playerPrimary);
      _photoSecondary = LsPlayerPhotos.resolve(widget.playerSecondary);
    } else {
      _loadPhaseLogos();
    }
    _run();
  }

  Future<void> _loadPhaseLogos() async {
    final homeName = _resolveClubName(widget.homeLabel ?? 'FC Lausanne-Sport');
    final awayName =
        _resolveClubName(widget.awayLabel ?? widget.playerPrimary);
    try {
      final home = await TeamLogoCache.resolve(
        teamName: homeName,
        remoteUrl: widget.homeLogoUrl,
      );
      final away = await TeamLogoCache.resolve(
        teamName: awayName,
        remoteUrl: widget.awayLogoUrl,
      );
      if (!mounted) return;
      setState(() {
        _homeLogo = home;
        _awayLogo = away;
      });
    } catch (_) {}
  }

  static String _resolveClubName(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return 'FC Lausanne-Sport';
    final lower = s.toLowerCase();
    if (lower == 'ls' ||
        lower == 'lausanne' ||
        lower.contains('lausanne')) {
      return 'FC Lausanne-Sport';
    }
    if (lower == 'sion' || lower.contains('fc sion')) return 'FC Sion';
    if (lower.contains('young boys') || lower == 'yb') {
      return 'BSC Young Boys';
    }
    if (lower.contains('servette')) return 'Servette FC';
    if (lower.contains('grasshopper') || lower == 'gc' || lower == 'gcz') {
      return 'Grasshopper Club Zurich';
    }
    if (lower.contains('zurich') || lower == 'fcz') return 'FC Zurich';
    if (lower.contains('basel') || lower == 'bas') return 'FC Basel 1893';
    if (lower.contains('lugano') || lower == 'lug') return 'FC Lugano';
    if (lower.contains('luzern') || lower == 'luz') return 'FC Luzern';
    if (lower.contains('st. gallen') ||
        lower.contains('st gallen') ||
        lower == 'sg') {
      return 'FC St. Gallen 1879';
    }
    if (lower.contains('winterthur') || lower == 'win') {
      return 'FC Winterthur';
    }
    if (lower.contains('thun')) return 'FC Thun';
    if (lower.contains('yverdon')) return 'Yverdon Sport FC';
    if (lower.contains('vevey')) return 'Vevey-Sports';
    if (lower.contains('concordia')) return 'FC Concordia Basel';
    return s;
  }

  static String _shortClubLabel(String raw) {
    var s = raw.trim();
    if (s.isEmpty) return '?';
    s = s
        .replaceFirst(RegExp(r'^FC\s+', caseSensitive: false), '')
        .replaceFirst(RegExp(r'^BSC\s+', caseSensitive: false), '')
        .replaceFirst(
          RegExp(r'^Grasshopper Club\s*', caseSensitive: false),
          'GC ',
        )
        .trim();
    if (s.toLowerCase().contains('lausanne')) return 'LS';
    if (s.length > 14) return '${s.substring(0, 13)}…';
    return s;
  }

  Future<void> _run() async {
    unawaited(_cam.forward());
    await _flash.forward();
    unawaited(_main.forward());
    final hold = switch (widget.kind) {
      MatchEventKind.substitution => 4200,
      MatchEventKind.kickoff ||
      MatchEventKind.halfTime ||
      MatchEventKind.secondHalf ||
      MatchEventKind.fullTime =>
        5800,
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
    _cam.dispose();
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
    final homeName = _shortClubLabel(widget.homeLabel ?? 'LS');
    final awayName =
        _shortClubLabel(widget.awayLabel ?? widget.playerPrimary);

    return AnimatedBuilder(
      animation: Listenable.merge([_flash, _main, _pulse, _exit, _cam]),
      builder: (context, _) {
        final exitT = Curves.easeInCubic.transform(_exit.value);
        final flashT = Curves.easeOut.transform(_flash.value);
        final mainT =
            Curves.easeOutCubic.transform(_main.value.clamp(0.0, 1.0));
        final pulse = 0.96 + _pulse.value * 0.05;
        final camZoom = 1.1 - Curves.easeOutCubic.transform(_cam.value) * 0.1;

        final titleBeat = Curves.easeOutCubic.transform(
          (mainT / 0.35).clamp(0.0, 1.0),
        );
        final logosBeat = Curves.easeOutCubic.transform(
          ((mainT - 0.18) / 0.35).clamp(0.0, 1.0),
        );
        final scoreBeat = Curves.easeOutCubic.transform(
          ((mainT - 0.42) / 0.3).clamp(0.0, 1.0),
        );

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
              child: Transform.scale(
                scale: camZoom,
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
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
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
                                if (isPhase) ...[
                                  Opacity(
                                    opacity: _o(titleBeat),
                                    child: Transform.scale(
                                      scale: 0.7 + titleBeat * 0.3,
                                      child: Text(
                                        _title,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontFamily: SalonTheme.displayFont,
                                          fontFamilyFallback:
                                              SalonTheme.fontFallbacks,
                                          color: Colors.white,
                                          fontSize: (size.shortestSide * 0.08)
                                              .clamp(30.0, 52.0),
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 3.5,
                                          shadows: [
                                            Shadow(
                                              color: _accent.withValues(
                                                alpha: 0.9,
                                              ),
                                              blurRadius: 32,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 22),
                                  Opacity(
                                    opacity: _o(logosBeat),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Transform.translate(
                                          offset: Offset(
                                            (1 - logosBeat) * -48,
                                            0,
                                          ),
                                          child: _PhaseClubBadge(
                                            label: homeName,
                                            logo: _homeLogo,
                                            accent: _accent,
                                            size: size.shortestSide * 0.2,
                                          ),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                          ),
                                          child: Column(
                                            children: [
                                              Icon(
                                                _phaseIcon,
                                                color: _accentSoft,
                                                size: 28,
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                'VS',
                                                style: TextStyle(
                                                  fontFamily: SalonTheme.uiFont,
                                                  color: Colors.white
                                                      .withValues(alpha: 0.55),
                                                  fontSize: 14,
                                                  letterSpacing: 3,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Transform.translate(
                                          offset: Offset(
                                            (1 - logosBeat) * 48,
                                            0,
                                          ),
                                          child: _PhaseClubBadge(
                                            label: awayName,
                                            logo: _awayLogo,
                                            accent: _accent,
                                            size: size.shortestSide * 0.2,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (score.isNotEmpty) ...[
                                    const SizedBox(height: 22),
                                    Opacity(
                                      opacity: _o(scoreBeat),
                                      child: Transform.translate(
                                        offset:
                                            Offset(0, (1 - scoreBeat) * 24),
                                        child: Text(
                                          score,
                                          style: TextStyle(
                                            fontFamily: SalonTheme.displayFont,
                                            color: _accentSoft,
                                            fontSize:
                                                (size.shortestSide * 0.11)
                                                    .clamp(40.0, 68.0),
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 3,
                                            shadows: [
                                              Shadow(
                                                color: _accent.withValues(
                                                  alpha: 0.7,
                                                ),
                                                blurRadius: 24,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                  if (team.isNotEmpty ||
                                      detail.isNotEmpty) ...[
                                    const SizedBox(height: 14),
                                    Opacity(
                                      opacity: _o(scoreBeat),
                                      child: Text(
                                        detail.isNotEmpty ? detail : team,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontFamily: SalonTheme.uiFont,
                                          color: Colors.white
                                              .withValues(alpha: 0.5),
                                          fontSize: 14,
                                          letterSpacing: 1.2,
                                        ),
                                      ),
                                    ),
                                  ],
                                ] else ...[
                                  if (widget.kind ==
                                      MatchEventKind.substitution)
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
                                      red: widget.kind ==
                                          MatchEventKind.redCard,
                                      size: size.shortestSide * 0.28,
                                      photo: _photoPrimary,
                                    ),
                                  const SizedBox(height: 22),
                                  Text(
                                    _title,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontFamily: SalonTheme.displayFont,
                                      fontFamilyFallback:
                                          SalonTheme.fontFallbacks,
                                      color: Colors.white,
                                      fontSize: (size.shortestSide * 0.075)
                                          .clamp(28.0, 48.0),
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 3,
                                      shadows: [
                                        Shadow(
                                          color:
                                              _accent.withValues(alpha: 0.85),
                                          blurRadius: 28,
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (minute.isNotEmpty) ...[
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
                                  const SizedBox(height: 18),
                                  if (widget.kind ==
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
                                        fontFamilyFallback:
                                            SalonTheme.fontFallbacks,
                                        color: Colors.white,
                                        fontSize: 36,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: 1.5,
                                        shadows: [
                                          Shadow(
                                            color: _accent.withValues(
                                              alpha: 0.7,
                                            ),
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
                                        color: Colors.white
                                            .withValues(alpha: 0.65),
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
                                        color: Colors.white
                                            .withValues(alpha: 0.4),
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PhaseClubBadge extends StatelessWidget {
  const _PhaseClubBadge({
    required this.label,
    required this.accent,
    required this.size,
    this.logo,
  });

  final String label;
  final Color accent;
  final double size;
  final ImageProvider? logo;

  @override
  Widget build(BuildContext context) {
    final letter = label.trim().isEmpty
        ? '?'
        : label.trim().substring(0, 1).toUpperCase();
    return Column(
      children: [
        Container(
          width: size,
          height: size,
          padding: EdgeInsets.all(size * 0.14),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.black.withValues(alpha: 0.45),
            border: Border.all(
              color: accent.withValues(alpha: 0.85),
              width: 3,
            ),
            boxShadow: [
              BoxShadow(
                color: accent.withValues(alpha: 0.45),
                blurRadius: 28,
                spreadRadius: 1,
              ),
            ],
          ),
          child: logo != null
              ? Image(
                  image: logo!,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => Center(
                    child: Text(
                      letter,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: size * 0.32,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                )
              : Center(
                  child: Text(
                    letter,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: size * 0.32,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: size * 1.35,
          child: Text(
            label.toUpperCase(),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: SalonTheme.uiFont,
              color: Colors.white.withValues(alpha: 0.75),
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
        ),
      ],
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
