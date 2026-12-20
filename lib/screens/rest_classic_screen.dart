import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import '../services/agenda_helpers.dart';
import '../services/ls_match_service.dart';
import '../services/nest_music_service.dart';
import '../services/swiss_national_service.dart';
import '../services/team_logo_cache.dart';
import '../services/weather_service.dart';
import '../theme.dart';
import '../widgets/photo_backdrop.dart';
import '../widgets/rest_music_bubble.dart';
import '../widgets/snowfall.dart';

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
    this.dayContext = 'off',
    this.presencePlace,
    this.playback,
    this.leaveAt,
    this.leaveHomeLabel,
    this.showClimate = true,
    this.showWeather = true,
    this.showNextEvent = true,
    this.showSnow = true,
    this.wallpaperId = '',
    this.lsMatches = const [],
    this.hockeyMatches = const [],
    this.swissLive,
    this.skiLive = const [],
    this.onMusicPlayPause,
    this.onMusicPrevious,
    this.onMusicNext,
    this.onMusicStop,
    this.onOpenMusic,
    this.onLyricsFullscreen,
    this.onOpenWeather,
    this.onOpenAgenda,
    this.onOpenSports,
    this.onOpenLiveLs,
    this.onOpenLiveHockey,
    this.onOpenLiveSwiss,
    this.onOpenLiveSki,
    this.onOpenServices,
    this.serviceAlert,
    this.serviceDownNames = const [],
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
  final String dayContext;
  final String? presencePlace;
  final NestPlayback? playback;
  final String? leaveAt;
  final String? leaveHomeLabel;
  final bool showClimate;
  final bool showWeather;
  final bool showNextEvent;
  final bool showSnow;
  final String wallpaperId;
  final List<LsMatch> lsMatches;
  final List<HockeyMatch> hockeyMatches;
  /// Nati / Suisse en direct → remplace les 2 prochains matchs.
  final SwissNationalLiveMatch? swissLive;
  /// Courses de ski alpin en cours → remplacent les prochains matchs.
  final List<AlpineSkiRace> skiLive;
  final VoidCallback? onMusicPlayPause;
  final VoidCallback? onMusicPrevious;
  final VoidCallback? onMusicNext;
  final VoidCallback? onMusicStop;
  final VoidCallback? onOpenMusic;
  final VoidCallback? onLyricsFullscreen;
  final VoidCallback? onOpenWeather;
  final VoidCallback? onOpenAgenda;
  final VoidCallback? onOpenSports;
  final ValueChanged<LsMatch>? onOpenLiveLs;
  final ValueChanged<HockeyMatch>? onOpenLiveHockey;
  final VoidCallback? onOpenLiveSwiss;
  final ValueChanged<AlpineSkiRace>? onOpenLiveSki;
  final VoidCallback? onOpenServices;
  final String? serviceAlert;
  final List<String> serviceDownNames;

  @override
  State<RestClassicScreen> createState() => _RestClassicScreenState();
}

class _RestClassicScreenState extends State<RestClassicScreen>
    with TickerProviderStateMixin {
  late final AnimationController _enter;
  late final AnimationController _breathe;
  late final AnimationController _pulse;
  late final ValueNotifier<DateTime> _liveNow;
  Timer? _clockTick;

  @override
  void initState() {
    super.initState();
    _liveNow = ValueNotifier(widget.now);
    _clockTick = Timer.periodic(const Duration(seconds: 1), (_) {
      _liveNow.value = DateTime.now();
    });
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
  void didUpdateWidget(covariant RestClassicScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Garde une base à jour si le parent pousse un nouvel instant (sans timer).
    if (oldWidget.now != widget.now &&
        widget.now.difference(_liveNow.value).abs() > const Duration(seconds: 2)) {
      _liveNow.value = widget.now;
    }
  }

  @override
  void dispose() {
    _clockTick?.cancel();
    _liveNow.dispose();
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

    final night = widget.dimmed;
    final place = (widget.leaveHomeLabel ?? '').trim().isNotEmpty
        ? widget.leaveHomeLabel!.trim()
        : 'Bercher';
    final w = widget.showWeather ? widget.weather : null;
    final next = widget.showNextEvent ? widget.nextEvent : null;
    final showMusic = RestMusicBubble.shouldShow(widget.playback) &&
        widget.onMusicPlayPause != null &&
        widget.onMusicPrevious != null &&
        widget.onMusicNext != null;

    // Fond / neige / dock hors des AnimatedBuilder → évite le clinotement
    // (rebuild 60 fps du wallpaper + BackdropFilter musique).
    return Scaffold(
      backgroundColor: SalonTheme.bg,
      body: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: AdaptiveWallpaper(
              wallpaperId: widget.wallpaperId,
              dimmed: night,
            ),
          ),
          if (widget.showSnow)
            const RepaintBoundary(child: Snowfall()),
          AnimatedBuilder(
            animation: Listenable.merge([_enter, _breathe]),
            builder: (context, _) {
              final enter = Curves.easeOutCubic.transform(_enter.value);
              final breath = _breathe.value;
              return Align(
                alignment: const Alignment(0, -0.06),
                child: Opacity(
                  opacity: enter,
                  child: IgnorePointer(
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
              );
            },
          ),
          AnimatedBuilder(
            animation: _enter,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(28, 18, 28, 18),
                child: Column(
                  children: [
                    _TopRow(place: place),
                    if (widget.serviceDownNames.isNotEmpty ||
                        (widget.serviceAlert ?? '').trim().isNotEmpty) ...[
                      const SizedBox(height: 12),
                      GestureDetector(
                        onTap: widget.onOpenServices,
                        child: _ServiceDownBanner(
                          names: widget.serviceDownNames.isNotEmpty
                              ? widget.serviceDownNames
                              : [widget.serviceAlert!.trim()],
                        ),
                      ),
                    ],
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          ValueListenableBuilder<DateTime>(
                            valueListenable: _liveNow,
                            builder: (context, now, _) {
                              return _CinemaClock(
                                hour: DateFormat('HH').format(now),
                                minute: DateFormat('mm').format(now),
                                pulse: _pulse,
                              );
                            },
                          ),
                          const SizedBox(height: 14),
                          ValueListenableBuilder<DateTime>(
                            valueListenable: _liveNow,
                            builder: (context, now, _) {
                              return Text(
                                DateFormat('EEEE d MMMM', 'fr_FR').format(now),
                                style: TextStyle(
                                  fontFamily: SalonTheme.uiFont,
                                  fontFamilyFallback: SalonTheme.fontFallbacks,
                                  color: Colors.white.withValues(alpha: 0.78),
                                  fontSize: 22,
                                  fontWeight: FontWeight.w500,
                                  letterSpacing: 3.2,
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 16),
                        ],
                      ),
                    ),
                    if (showMusic) ...[
                      GestureDetector(
                        onTap: () {},
                        child: RestMusicBubble(
                          playback: widget.playback!,
                          onPlayPause: widget.onMusicPlayPause!,
                          onPrevious: widget.onMusicPrevious!,
                          onNext: widget.onMusicNext!,
                          onStop: widget.onMusicStop,
                          onOpen: widget.onOpenMusic,
                          onLyricsFullscreen: widget.onLyricsFullscreen,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    ValueListenableBuilder<DateTime>(
                      valueListenable: _liveNow,
                      builder: (context, now, _) {
                        return _BottomDock(
                          weather: w,
                          roomTemp:
                              widget.showClimate ? widget.roomTemp : null,
                          roomHumidity: widget.showClimate
                              ? widget.roomHumidity
                              : null,
                          nextEvent: next,
                          now: now,
                          lsMatches: widget.lsMatches,
                          hockeyMatches: widget.hockeyMatches,
                          swissLive: widget.swissLive,
                          skiLive: widget.skiLive,
                          onOpenWeather: widget.onOpenWeather,
                          onOpenAgenda: widget.onOpenAgenda,
                          onOpenSports: widget.onOpenSports,
                          onOpenLiveLs: widget.onOpenLiveLs,
                          onOpenLiveHockey: widget.onOpenLiveHockey,
                          onOpenLiveSwiss: widget.onOpenLiveSwiss,
                          onOpenLiveSki: widget.onOpenLiveSki,
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
            builder: (context, child) {
              final enter = Curves.easeOutCubic.transform(_enter.value);
              final contentOpacity = (night ? 0.62 : 1.0) * enter;
              return Opacity(
                opacity: contentOpacity,
                child: Transform.translate(
                  offset: Offset(0, (1 - enter) * 24),
                  child: child,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ServiceDownBanner extends StatelessWidget {
  const _ServiceDownBanner({required this.names});

  final List<String> names;

  @override
  Widget build(BuildContext context) {
    final label = names.length == 1
        ? 'Service indisponible'
        : '${names.length} services indisponibles';
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                const Color(0xCC4A1F28),
                const Color(0xAA2A1520),
                Colors.black.withValues(alpha: 0.35),
              ],
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: SalonTheme.danger.withValues(alpha: 0.42),
            ),
            boxShadow: [
              BoxShadow(
                color: SalonTheme.danger.withValues(alpha: 0.18),
                blurRadius: 22,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: SalonTheme.danger.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: SalonTheme.danger.withValues(alpha: 0.35),
                  ),
                ),
                child: const Icon(
                  Icons.cloud_off_rounded,
                  color: SalonTheme.danger,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label.toUpperCase(),
                      style: TextStyle(
                        fontFamily: SalonTheme.uiFont,
                        fontFamilyFallback: SalonTheme.fontFallbacks,
                        color: SalonTheme.danger.withValues(alpha: 0.9),
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.4,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final name in names)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.12),
                              ),
                            ),
                            child: Text(
                              name,
                              style: const TextStyle(
                                fontFamily: SalonTheme.uiFont,
                                fontFamilyFallback: SalonTheme.fontFallbacks,
                                color: SalonTheme.text,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Icon(
                  Icons.chevron_right_rounded,
                  color: Colors.white.withValues(alpha: 0.4),
                  size: 22,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopRow extends StatelessWidget {
  const _TopRow({required this.place});

  final String place;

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
      ],
    );
  }
}

class _CinemaClock extends StatelessWidget {
  const _CinemaClock({
    required this.hour,
    required this.minute,
    required this.pulse,
  });

  final String hour;
  final String minute;
  final Animation<double> pulse;

  @override
  Widget build(BuildContext context) {
    TextStyle digitStyle() => TextStyle(
          fontFamily: SalonTheme.displayFont,
          fontFamilyFallback: SalonTheme.fontFallbacks,
          fontSize: 148,
          fontWeight: FontWeight.w500,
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
          child: AnimatedBuilder(
            animation: pulse,
            builder: (context, _) {
              final colonGlow = 0.55 + pulse.value * 0.45;
              return Opacity(
                opacity: colonGlow.clamp(0.35, 1.0),
                child: Text(
                  ':',
                  style: digitStyle().copyWith(
                    letterSpacing: 0,
                    color: SalonTheme.sand,
                  ),
                ),
              );
            },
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
    required this.now,
    this.lsMatches = const [],
    this.hockeyMatches = const [],
    this.swissLive,
    this.skiLive = const [],
    this.onOpenWeather,
    this.onOpenAgenda,
    this.onOpenSports,
    this.onOpenLiveLs,
    this.onOpenLiveHockey,
    this.onOpenLiveSwiss,
    this.onOpenLiveSki,
  });

  final WeatherSnapshot? weather;
  final double? roomTemp;
  final double? roomHumidity;
  final CalendarEvent? nextEvent;
  final DateTime now;
  final List<LsMatch> lsMatches;
  final List<HockeyMatch> hockeyMatches;
  final SwissNationalLiveMatch? swissLive;
  final List<AlpineSkiRace> skiLive;
  final VoidCallback? onOpenWeather;
  final VoidCallback? onOpenAgenda;
  final VoidCallback? onOpenSports;
  final ValueChanged<LsMatch>? onOpenLiveLs;
  final ValueChanged<HockeyMatch>? onOpenLiveHockey;
  final VoidCallback? onOpenLiveSwiss;
  final ValueChanged<AlpineSkiRace>? onOpenLiveSki;

  /// Jour J = match du jour (même terminé). Le lendemain = prochain à venir.
  LsMatch? get _nextLs {
    final today = lsMatches.where((m) => m.isToday).toList();
    if (today.isNotEmpty) {
      today.sort((a, b) {
        if (a.isLive != b.isLive) return a.isLive ? -1 : 1;
        return b.date.compareTo(a.date);
      });
      return today.first;
    }
    final upcoming = lsMatches.where((m) => !m.isFinished).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    return upcoming.isEmpty ? null : upcoming.first;
  }

  /// Jour J = match du jour (même terminé). Le lendemain = prochain à venir.
  HockeyMatch? get _nextHockey {
    final today = hockeyMatches.where((m) => m.isToday).toList();
    if (today.isNotEmpty) {
      today.sort((a, b) {
        if (a.isLive != b.isLive) return a.isLive ? -1 : 1;
        return b.date.compareTo(a.date);
      });
      return today.first;
    }
    final upcoming = hockeyMatches.where((m) => !m.isFinished).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    return upcoming.isEmpty ? null : upcoming.first;
  }

  @override
  Widget build(BuildContext context) {
    final ls = _nextLs;
    final hk = _nextHockey;

    final left = <Widget>[];
    if (weather != null) {
      left.add(
        _DockInfoLine(
          icon: WeatherLabels.icon(weather!.code),
          title:
              '${weather!.temperature.toStringAsFixed(0)}° · ${WeatherLabels.phrase(weather!.code)}',
          subtitle:
              '${weather!.minTemp.round()}° / ${weather!.maxTemp.round()}°'
              '${weather!.humidity != null ? ' · ${weather!.humidity!.round()}%' : ''}',
          onTap: onOpenWeather,
        ),
      );
    }
    if (roomTemp != null) {
      left.add(
        _DockInfoLine(
          icon: Icons.thermostat_rounded,
          title: '${roomTemp!.toStringAsFixed(1)}° salon',
          subtitle: roomHumidity == null
              ? 'Climat'
              : '${roomHumidity!.round()}% humidité',
        ),
      );
    }
    if (nextEvent != null) {
      left.add(
        _DockInfoLine(
          icon: Icons.event_rounded,
          title: nextEvent!.title,
          subtitle:
              '${AgendaHelpers.calendarName(nextEvent!)} · ${AgendaHelpers.scheduleLabel(nextEvent!)}',
          emphasize: AgendaHelpers.isSoon(nextEvent!, now),
          onTap: onOpenAgenda,
        ),
      );
    }

    final matches = <Widget>[];
    final swiss = swissLive;
    final ski = skiLive.where((r) => r.isLive).take(2).toList();
    if (swiss != null || ski.isNotEmpty) {
      if (swiss != null) {
        matches.add(_DockMatchLine.swiss(
          swiss,
          onTap: onOpenLiveSwiss ?? onOpenSports,
        ));
      }
      for (final race in ski) {
        matches.add(_DockSkiLine(
          race: race,
          onTap: onOpenLiveSki != null
              ? () => onOpenLiveSki!(race)
              : onOpenSports,
        ));
      }
    } else {
      if (ls != null) {
        matches.add(_DockMatchLine.ls(
          ls,
          onTap: ls.isLive && onOpenLiveLs != null
              ? () => onOpenLiveLs!(ls)
              : onOpenSports,
        ));
      }
      if (hk != null) {
        matches.add(_DockMatchLine.hockey(
          hk,
          onTap: hk.isLive && onOpenLiveHockey != null
              ? () => onOpenLiveHockey!(hk)
              : onOpenSports,
        ));
      }
    }

    if (left.isEmpty && matches.isEmpty) return const SizedBox.shrink();

    // Même verre flouté que GlassCard (agenda / blocs accueil).
    final radius = BorderRadius.circular(26);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: SalonTheme.softLift,
      ),
      child: ClipRRect(
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              color: SalonTheme.glass,
              border: Border.all(color: SalonTheme.glassBorder),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withValues(alpha: 0.10),
                  Colors.white.withValues(alpha: 0.03),
                  Colors.black.withValues(alpha: 0.22),
                ],
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 22, 24, 22),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (left.isNotEmpty)
                      Expanded(
                        flex: 5,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (var i = 0; i < left.length; i++) ...[
                              if (i > 0) const SizedBox(height: 16),
                              left[i],
                            ],
                          ],
                        ),
                      ),
                    if (left.isNotEmpty && matches.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: Container(
                          width: 1.5,
                          color: Colors.white.withValues(alpha: 0.14),
                        ),
                      ),
                    if (matches.isNotEmpty)
                      Expanded(
                        flex: 6,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (var i = 0; i < matches.length; i++) ...[
                              if (i > 0) const SizedBox(height: 16),
                              matches[i],
                            ],
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DockInfoLine extends StatelessWidget {
  const _DockInfoLine({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.emphasize = false,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool emphasize;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      children: [
        Icon(
          icon,
          size: 28,
          color: emphasize
              ? SalonTheme.accent
              : SalonTheme.sand.withValues(alpha: 0.9),
        ),
        const SizedBox(width: 14),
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
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: SalonTheme.uiFont,
                  color: emphasize
                      ? SalonTheme.accent
                      : Colors.white.withValues(alpha: 0.55),
                  fontSize: 16,
                  height: 1.15,
                ),
              ),
            ],
          ),
        ),
      ],
    );
    if (onTap == null) return row;
    // Absorbe le tap veille → ouvre la page.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: row,
    );
  }
}

class _DockMatchLine extends StatelessWidget {
  const _DockMatchLine({
    required this.sportIcon,
    required this.teamsLabel,
    required this.when,
    required this.homeName,
    required this.homeUrl,
    required this.homeFallback,
    required this.awayName,
    required this.awayUrl,
    required this.awayFallback,
    this.live = false,
    this.featured = false,
    this.onTap,
  });

  factory _DockMatchLine.ls(LsMatch match, {VoidCallback? onTap}) {
    // Titre = même ordre que les logos (domicile · extérieur).
    final teams = '${match.homeLabel} · ${match.awayLabel}';
    final clock = match.liveClockLabel;
    final String when;
    if (match.isLive) {
      when = match.hasScore
          ? '${match.scoreLabel}${clock.isNotEmpty ? ' · $clock' : ''}'
          : (clock.isNotEmpty ? clock : 'EN DIRECT');
    } else if (match.hasScore && match.isFinished) {
      when = match.scoreLabel;
    } else {
      when =
          '${LsMatchService.formatShortDate(match.date).replaceFirst("Aujourd'hui", 'Auj.')} · ${match.kickoff}';
    }
    return _DockMatchLine(
      sportIcon: Icons.sports_soccer_rounded,
      teamsLabel: teams,
      when: when,
      live: match.isLive,
      homeName: match.homeTeam,
      homeUrl: match.homeLogoUrl,
      homeFallback: match.homeLabel,
      awayName: match.awayTeam,
      awayUrl: match.awayLogoUrl,
      awayFallback: match.awayLabel,
      onTap: onTap,
    );
  }

  factory _DockMatchLine.hockey(HockeyMatch match, {VoidCallback? onTap}) {
    final homeLabel =
        match.homeShort.isNotEmpty ? match.homeShort : match.homeName;
    final awayLabel =
        match.awayShort.isNotEmpty ? match.awayShort : match.awayName;
    final teams = '$homeLabel · $awayLabel';
    final period = match.livePeriodLabel;
    final clock = match.liveClockLabel;
    final liveMeta = [
      if (period.isNotEmpty) period,
      if (clock.isNotEmpty) clock,
    ].join(' · ');
    final String when;
    if (match.isLive) {
      when = match.hasScore
          ? '${match.scoreLabel}${liveMeta.isNotEmpty ? ' · $liveMeta' : ''}'
          : (liveMeta.isNotEmpty ? liveMeta : 'EN DIRECT');
    } else if (match.hasScore && match.isFinished) {
      when = match.scoreLabel;
    } else {
      when =
          '${LsMatchService.formatShortDate(match.date).replaceFirst("Aujourd'hui", 'Auj.')} · ${match.kickoff}';
    }
    return _DockMatchLine(
      sportIcon: Icons.sports_hockey,
      teamsLabel: teams,
      when: when,
      live: match.isLive,
      homeName: match.homeName,
      homeUrl: match.homeLogoUrl,
      homeFallback: homeLabel,
      awayName: match.awayName,
      awayUrl: match.awayLogoUrl,
      awayFallback: awayLabel,
      onTap: onTap,
    );
  }

  factory _DockMatchLine.swiss(
    SwissNationalLiveMatch match, {
    VoidCallback? onTap,
  }) {
    final teams = '${match.homeShort} · ${match.awayShort}';
    final when =
        '${match.scoreLabel}${match.clockLabel.isNotEmpty ? ' · ${match.clockLabel}' : ''}';
    return _DockMatchLine(
      sportIcon: match.isFootball
          ? Icons.sports_soccer_rounded
          : Icons.sports_hockey,
      teamsLabel: teams,
      when: when,
      live: true,
      featured: true,
      homeName: match.homeName,
      homeUrl: match.homeLogoUrl,
      homeFallback: match.homeShort,
      awayName: match.awayName,
      awayUrl: match.awayLogoUrl,
      awayFallback: match.awayShort,
      onTap: onTap,
    );
  }

  final IconData sportIcon;
  final String teamsLabel;
  final String when;
  final String homeName;
  final String homeUrl;
  final String homeFallback;
  final String awayName;
  final String awayUrl;
  final String awayFallback;
  final bool live;
  final bool featured;
  final VoidCallback? onTap;

  bool get _showLiveScore => live && when.contains('–');

  @override
  Widget build(BuildContext context) {
    // Live : sous-titre = chrono/période ; score mis en avant à droite.
    final subtitle = live
        ? (_showLiveScore
            ? 'EN DIRECT${when.contains('·') ? ' · ${when.split('·').skip(1).join('·').trim()}' : ''}'
            : 'EN DIRECT · $when')
        : when;
    final scoreOnly = _showLiveScore ? when.split('·').first.trim() : null;
    final row = Row(
      children: [
        _DockLogo(
          key: ValueKey('dock-logo|$homeName|$homeUrl'),
          teamName: homeName,
          remoteUrl: homeUrl,
          fallback: homeFallback,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(
            'vs',
            style: TextStyle(
              fontFamily: SalonTheme.uiFont,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.4,
              color: Colors.white.withValues(alpha: 0.4),
            ),
          ),
        ),
        _DockLogo(
          key: ValueKey('dock-logo|$awayName|$awayUrl'),
          teamName: awayName,
          remoteUrl: awayUrl,
          fallback: awayFallback,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                teamsLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: SalonTheme.uiFont,
                  fontFamilyFallback: SalonTheme.fontFallbacks,
                  color: featured ? SalonTheme.sand : Colors.white,
                  fontSize: featured ? 24 : 22,
                  fontWeight: FontWeight.w600,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: SalonTheme.uiFont,
                  color: live
                      ? SalonTheme.on
                      : Colors.white.withValues(alpha: 0.55),
                  fontSize: 16,
                  fontWeight: live ? FontWeight.w600 : FontWeight.w400,
                  height: 1.15,
                ),
              ),
            ],
          ),
        ),
        if (scoreOnly != null) ...[
          const SizedBox(width: 10),
          Text(
            scoreOnly,
            style: TextStyle(
              fontFamily: SalonTheme.displayFont,
              fontFamilyFallback: SalonTheme.fontFallbacks,
              fontSize: featured ? 34 : 30,
              fontWeight: FontWeight.w500,
              letterSpacing: 0.5,
              color: live ? SalonTheme.on : Colors.white,
            ),
          ),
        ],
        const SizedBox(width: 10),
        Icon(
          sportIcon,
          size: 24,
          color: featured
              ? SalonTheme.accent
              : SalonTheme.sand.withValues(alpha: 0.6),
        ),
      ],
    );
    if (onTap == null) return row;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: row,
    );
  }
}

class _DockSkiLine extends StatelessWidget {
  const _DockSkiLine({required this.race, this.onTap});

  final AlpineSkiRace race;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final leader = race.results.isEmpty ? '' : race.results.first.name;
    final subtitle = [
      'EN COURS',
      '${race.disciplineShort} ${race.genderShort}',
      if (race.runLabel.isNotEmpty) race.runLabel,
      if (leader.isNotEmpty) leader,
    ].join(' · ');
    final row = Row(
      children: [
        const Icon(
          Icons.downhill_skiing,
          size: 28,
          color: SalonTheme.sand,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                race.place,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: SalonTheme.uiFont,
                  fontFamilyFallback: SalonTheme.fontFallbacks,
                  color: SalonTheme.sand,
                  fontSize: 24,
                  fontWeight: FontWeight.w600,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: SalonTheme.uiFont,
                  color: SalonTheme.on,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  height: 1.15,
                ),
              ),
            ],
          ),
        ),
      ],
    );
    if (onTap == null) return row;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: row,
    );
  }
}

class _DockLogo extends StatefulWidget {
  const _DockLogo({
    super.key,
    required this.teamName,
    required this.remoteUrl,
    required this.fallback,
  });

  final String teamName;
  final String remoteUrl;
  final String fallback;

  @override
  State<_DockLogo> createState() => _DockLogoState();
}

class _DockLogoState extends State<_DockLogo> {
  ImageProvider? _image;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _DockLogo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.teamName != widget.teamName ||
        oldWidget.remoteUrl != widget.remoteUrl) {
      setState(() => _image = null);
      _load();
    }
  }

  Future<void> _load() async {
    final img = await TeamLogoCache.resolve(
      teamName: widget.teamName,
      remoteUrl: widget.remoteUrl,
    );
    if (!mounted) return;
    setState(() => _image = img);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 36,
      height: 36,
      child: _image != null
          ? Image(image: _image!, fit: BoxFit.contain)
          : Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                color: Colors.white.withValues(alpha: 0.08),
              ),
              child: Text(
                widget.fallback.trim().isNotEmpty
                    ? widget.fallback.trim().substring(0, 1).toUpperCase()
                    : '?',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Colors.white70,
                ),
              ),
            ),
    );
  }
}

