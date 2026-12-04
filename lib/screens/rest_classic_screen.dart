import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import '../services/agenda_helpers.dart';
import '../services/ls_match_service.dart';
import '../services/nest_music_service.dart';
import '../services/weather_service.dart';
import '../theme.dart';
import '../widgets/photo_backdrop.dart';
import '../widgets/rest_music_bubble.dart';

/// Veille classique — fond sunset (comme le démarrage), horloge cinéma.
class RestClassicScreen extends StatefulWidget {
  const RestClassicScreen({
    super.key,
    required this.now,
    required this.dimmed,
    this.blackout = false,
    this.weather,
    this.roomTemp,
    this.roomHumidity,
    this.nextEvent,
    this.upcomingEvents = const [],
    this.todayEvents = const [],
    this.todayEventCount = 0,
    this.todayMatch,
    this.nextMatch,
    this.dayContext = 'off',
    this.presencePlace,
    this.playback,
    this.leaveAt,
    this.leaveHomeLabel,
    this.partyGuestCount,
    this.partyTitle,
    this.showClimate = true,
    this.showWeather = true,
    this.showNextEvent = true,
    this.onMusicPlayPause,
    this.onMusicPrevious,
    this.onMusicNext,
    this.onMusicStop,
    this.onOpenMusic,
  });

  final DateTime now;
  final bool dimmed;
  final bool blackout;
  final WeatherSnapshot? weather;
  final double? roomTemp;
  final double? roomHumidity;
  final CalendarEvent? nextEvent;
  final List<CalendarEvent> upcomingEvents;
  final List<CalendarEvent> todayEvents;
  final int todayEventCount;
  final LsMatch? todayMatch;
  final LsMatch? nextMatch;
  final String dayContext;
  final String? presencePlace;
  final NestPlayback? playback;
  final String? leaveAt;
  final String? leaveHomeLabel;
  final int? partyGuestCount;
  final String? partyTitle;
  final bool showClimate;
  final bool showWeather;
  final bool showNextEvent;
  final VoidCallback? onMusicPlayPause;
  final VoidCallback? onMusicPrevious;
  final VoidCallback? onMusicNext;
  final VoidCallback? onMusicStop;
  final VoidCallback? onOpenMusic;

  @override
  State<RestClassicScreen> createState() => _RestClassicScreenState();
}

class _RestClassicScreenState extends State<RestClassicScreen>
    with TickerProviderStateMixin {
  late final AnimationController _enter;
  late final AnimationController _breathe;
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _enter = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..forward();
    _breathe = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4200),
    )..repeat(reverse: true);
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _enter.dispose();
    _breathe.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.blackout) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: SizedBox.expand(),
      );
    }

    final now = widget.now;
    final night = widget.dimmed;
    final hour = DateFormat('HH').format(now);
    final minute = DateFormat('mm').format(now);
    final dateLabel =
        DateFormat('EEEE d MMMM', 'fr_FR').format(now);
    final place = (widget.leaveHomeLabel ?? '').trim().isNotEmpty
        ? widget.leaveHomeLabel!.trim()
        : 'Bercher';
    final w = widget.showWeather ? widget.weather : null;
    final next = widget.showNextEvent ? widget.nextEvent : null;
    final match = widget.todayMatch ?? widget.nextMatch;
    final playing = widget.playback != null &&
        (widget.playback!.playing ||
            (widget.playback!.title ?? '').trim().isNotEmpty);

    return Scaffold(
      backgroundColor: SalonTheme.bg,
      body: AnimatedBuilder(
        animation: Listenable.merge([_enter, _breathe, _pulse]),
        builder: (context, _) {
          final enter = Curves.easeOutCubic.transform(_enter.value);
          final breath = _breathe.value;
          final contentOpacity = (night ? 0.62 : 1.0) * enter;

          return Stack(
            fit: StackFit.expand,
            children: [
              // Même fond que le splash / démarrage
              Image.asset(
                PhotoBackdrop.bundledWallpaper,
                fit: BoxFit.cover,
                alignment: Alignment.center,
                errorBuilder: (_, __, ___) => const ColoredBox(
                  color: Color(0xFF1A120E),
                ),
              ),
              // Voile léger — laisse le sunset bien visible
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: night ? 0.48 : 0.28),
                      Colors.black.withValues(alpha: night ? 0.18 : 0.06),
                      const Color(0xFF1A100C).withValues(alpha: night ? 0.62 : 0.42),
                    ],
                    stops: const [0.0, 0.45, 1.0],
                  ),
                ),
              ),
              // Halo chaud derrière l'horloge
              Align(
                alignment: const Alignment(0, -0.06),
                child: Opacity(
                  opacity: enter,
                  child: Container(
                    width: 460 + breath * 48,
                    height: 300 + breath * 28,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          SalonTheme.sand.withValues(
                            alpha: (night ? 0.12 : 0.22) + breath * 0.1,
                          ),
                          const Color(0xFFFF8A4C).withValues(alpha: 0.08),
                          Colors.transparent,
                        ],
                        stops: const [0.0, 0.4, 1.0],
                      ),
                    ),
                  ),
                ),
              ),
              Opacity(
                opacity: contentOpacity,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(28, 18, 28, 18),
                    child: Column(
                      children: [
                        _TopRow(
                          place: place,
                          playing: playing,
                          track: widget.playback?.displayTitle,
                          onTrackTap: playing ? widget.onOpenMusic : null,
                        ),
                        Expanded(
                          child: Transform.translate(
                            offset: Offset(0, (1 - enter) * 24),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _CinemaClock(
                                  hour: hour,
                                  minute: minute,
                                  colonGlow: 0.55 + _pulse.value * 0.45,
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  dateLabel,
                                  style: TextStyle(
                                    fontFamily: SalonTheme.uiFont,
                                    fontFamilyFallback:
                                        SalonTheme.fontFallbacks,
                                    color: Colors.white.withValues(alpha: 0.72),
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                    letterSpacing: 3.2,
                                  ),
                                ),
                                const SizedBox(height: 16),
                              ],
                            ),
                          ),
                        ),
                        if (RestMusicBubble.shouldShow(widget.playback) &&
                            widget.onMusicPlayPause != null &&
                            widget.onMusicPrevious != null &&
                            widget.onMusicNext != null) ...[
                          // Absorbe le tap (évite de sortir de la veille).
                          GestureDetector(
                            onTap: () {},
                            child: RestMusicBubble(
                              playback: widget.playback!,
                              onPlayPause: widget.onMusicPlayPause!,
                              onPrevious: widget.onMusicPrevious!,
                              onNext: widget.onMusicNext!,
                              onStop: widget.onMusicStop,
                              onOpen: widget.onOpenMusic,
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        _BottomDock(
                          weather: w,
                          roomTemp: widget.showClimate ? widget.roomTemp : null,
                          roomHumidity:
                              widget.showClimate ? widget.roomHumidity : null,
                          nextEvent: next,
                          match: match,
                          now: now,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _TopRow extends StatelessWidget {
  const _TopRow({
    required this.place,
    required this.playing,
    this.track,
    this.onTrackTap,
  });

  final String place;
  final bool playing;
  final String? track;
  final VoidCallback? onTrackTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'SALON',
              style: TextStyle(
                fontFamily: SalonTheme.displayFont,
                fontFamilyFallback: SalonTheme.fontFallbacks,
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w400,
                letterSpacing: 3.5,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '$place · Suisse',
              style: TextStyle(
                fontFamily: SalonTheme.uiFont,
                color: Colors.white.withValues(alpha: 0.5),
                fontSize: 12,
                letterSpacing: 0.6,
              ),
            ),
          ],
        ),
        const Spacer(),
        _Pill(
          icon: playing ? Icons.graphic_eq_rounded : Icons.touch_app_rounded,
          label: playing && (track ?? '').trim().isNotEmpty
              ? track!.trim()
              : 'Toucher pour réveiller',
          accent: playing,
          onTap: onTrackTap,
        ),
      ],
    );
  }
}

class _CinemaClock extends StatelessWidget {
  const _CinemaClock({
    required this.hour,
    required this.minute,
    required this.colonGlow,
  });

  final String hour;
  final String minute;
  final double colonGlow;

  @override
  Widget build(BuildContext context) {
    TextStyle digitStyle() => TextStyle(
          fontFamily: SalonTheme.displayFont,
          fontFamilyFallback: SalonTheme.fontFallbacks,
          fontSize: 148,
          fontWeight: FontWeight.w200,
          letterSpacing: -8,
          height: 0.88,
          color: Colors.white,
          shadows: [
            Shadow(
              color: Colors.black.withValues(alpha: 0.5),
              blurRadius: 40,
              offset: const Offset(0, 12),
            ),
            Shadow(
              color: SalonTheme.sand.withValues(alpha: 0.22),
              blurRadius: 56,
            ),
          ],
        );

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(hour, style: digitStyle()),
        Padding(
          padding: const EdgeInsets.only(bottom: 10, left: 2, right: 2),
          child: Opacity(
            opacity: colonGlow.clamp(0.35, 1.0),
            child: Text(
              ':',
              style: digitStyle().copyWith(
                letterSpacing: 0,
                color: SalonTheme.sand,
              ),
            ),
          ),
        ),
        Text(minute, style: digitStyle()),
      ],
    );
  }
}

class _BottomDock extends StatelessWidget {
  const _BottomDock({
    required this.weather,
    required this.roomTemp,
    required this.roomHumidity,
    required this.nextEvent,
    required this.match,
    required this.now,
  });

  final WeatherSnapshot? weather;
  final double? roomTemp;
  final double? roomHumidity;
  final CalendarEvent? nextEvent;
  final LsMatch? match;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 26, sigmaY: 26),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            color: Colors.black.withValues(alpha: 0.38),
            border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withValues(alpha: 0.10),
                Colors.white.withValues(alpha: 0.03),
                Colors.black.withValues(alpha: 0.25),
              ],
            ),
          ),
          child: Row(
            children: [
              if (weather != null)
                Expanded(
                  child: _DockTile(
                    icon: WeatherLabels.icon(weather!.code),
                    title:
                        '${weather!.temperature.toStringAsFixed(0)}° · ${WeatherLabels.phrase(weather!.code)}',
                    subtitle:
                        '${weather!.minTemp.round()}° / ${weather!.maxTemp.round()}°'
                        '${weather!.humidity != null ? ' · ${weather!.humidity!.round()}%' : ''}',
                  ),
                ),
              if (weather != null &&
                  (roomTemp != null || nextEvent != null || match != null))
                _vDivider(),
              if (roomTemp != null)
                Expanded(
                  child: _DockTile(
                    icon: Icons.thermostat_rounded,
                    title: '${roomTemp!.toStringAsFixed(1)}° salon',
                    subtitle: roomHumidity == null
                        ? 'Climat'
                        : '${roomHumidity!.round()}% humidité',
                  ),
                ),
              if (roomTemp != null && (nextEvent != null || match != null))
                _vDivider(),
              if (nextEvent != null)
                Expanded(
                  flex: 1,
                  child: _DockTile(
                    icon: Icons.event_rounded,
                    title: nextEvent!.title,
                    subtitle:
                        '${AgendaHelpers.countdownLabel(nextEvent!, now)}'
                        '${nextEvent!.allDay ? '' : ' · ${DateFormat('HH:mm').format(nextEvent!.start)}'}',
                    emphasize: AgendaHelpers.isSoon(nextEvent!, now),
                  ),
                )
              else if (match != null)
                Expanded(
                  child: _DockTile(
                    icon: Icons.sports_soccer_rounded,
                    title: match!.vsShortLabel,
                    subtitle:
                        '${LsMatchService.formatChipDate(match!.date)} · ${match!.kickoff}',
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _vDivider() => Container(
        width: 1,
        height: 42,
        margin: const EdgeInsets.symmetric(horizontal: 12),
        color: Colors.white.withValues(alpha: 0.12),
      );
}

class _DockTile extends StatelessWidget {
  const _DockTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.emphasize = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: (emphasize ? SalonTheme.accent : Colors.white)
                .withValues(alpha: emphasize ? 0.22 : 0.08),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.12),
            ),
          ),
          child: Icon(
            icon,
            size: 18,
            color: emphasize
                ? const Color(0xFFB3D0FF)
                : Colors.white.withValues(alpha: 0.9),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: SalonTheme.uiFont,
                  fontFamilyFallback: SalonTheme.fontFallbacks,
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: emphasize
                      ? const Color(0xFFB3D0FF)
                      : Colors.white.withValues(alpha: 0.5),
                  fontSize: 12,
                  fontWeight: emphasize ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.icon,
    required this.label,
    this.accent = false,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final bool accent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final body = ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 220),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            color: Colors.black.withValues(alpha: 0.35),
            border: Border.all(
              color: accent
                  ? SalonTheme.accent.withValues(alpha: 0.45)
                  : Colors.white.withValues(alpha: 0.14),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 14,
                color: accent
                    ? const Color(0xFFB3D0FF)
                    : Colors.white.withValues(alpha: 0.85),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: SalonTheme.uiFont,
                    color: Colors.white.withValues(alpha: 0.92),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (onTap == null) return body;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: body,
      ),
    );
  }
}
