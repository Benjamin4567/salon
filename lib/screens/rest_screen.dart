import 'package:flutter/material.dart';

import '../models.dart';
import '../services/ls_match_service.dart';
import '../services/nest_music_service.dart';
import '../services/weather_service.dart';
import '../widgets/rest_music_bubble.dart';
import 'rest_classic_screen.dart';
import 'rest_frameo_screen.dart';

/// Veille : Frameo (photos) ou classique, selon [mode].
class RestScreen extends StatelessWidget {
  const RestScreen({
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
    this.mode = 'frameo',
    this.slideSeconds = 10,
    this.shuffle = false,
    this.showClock = true,
    this.crossfadeMs = 900,
    this.onExit,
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
  /// `frameo` | `classic`
  final String mode;
  final int slideSeconds;
  final bool shuffle;
  final bool showClock;
  final int crossfadeMs;
  final VoidCallback? onExit;
  final VoidCallback? onMusicPlayPause;
  final VoidCallback? onMusicPrevious;
  final VoidCallback? onMusicNext;
  final VoidCallback? onMusicStop;
  final VoidCallback? onOpenMusic;

  @override
  Widget build(BuildContext context) {
    final classic = mode == 'classic';
    final body = classic
        ? GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onExit,
            child: RestClassicScreen(
              now: now,
              dimmed: dimmed,
              blackout: blackout,
              weather: weather,
              roomTemp: roomTemp,
              roomHumidity: roomHumidity,
              nextEvent: nextEvent,
              upcomingEvents: upcomingEvents,
              todayEvents: todayEvents,
              todayEventCount: todayEventCount,
              todayMatch: todayMatch,
              nextMatch: nextMatch,
              dayContext: dayContext,
              presencePlace: presencePlace,
              playback: playback,
              leaveAt: leaveAt,
              leaveHomeLabel: leaveHomeLabel,
              partyGuestCount: partyGuestCount,
              partyTitle: partyTitle,
              showClimate: showClimate,
              showWeather: showWeather,
              showNextEvent: showNextEvent,
              onMusicPlayPause: onMusicPlayPause,
              onMusicPrevious: onMusicPrevious,
              onMusicNext: onMusicNext,
              onMusicStop: onMusicStop,
              onOpenMusic: onOpenMusic,
            ),
          )
        : RestFrameoScreen(
            now: now,
            dimmed: dimmed,
            blackout: blackout,
            weather: weather,
            roomTemp: roomTemp,
            roomHumidity: roomHumidity,
            nextEvent: nextEvent,
            upcomingEvents: upcomingEvents,
            todayEvents: todayEvents,
            todayEventCount: todayEventCount,
            todayMatch: todayMatch,
            nextMatch: nextMatch,
            dayContext: dayContext,
            presencePlace: presencePlace,
            playback: playback,
            leaveAt: leaveAt,
            leaveHomeLabel: leaveHomeLabel,
            partyGuestCount: partyGuestCount,
            partyTitle: partyTitle,
            showClimate: showClimate,
            showWeather: showWeather,
            showNextEvent: showNextEvent,
            slideSeconds: slideSeconds,
            shuffle: shuffle,
            showClock: showClock,
            crossfadeMs: crossfadeMs,
            onExit: onExit,
          );

    // Classic : bulle intégrée au layout (au-dessus météo/agenda).
    // Frameo : overlay bas — pas de dock infos.
    final showOverlay = !classic &&
        !blackout &&
        RestMusicBubble.shouldShow(playback) &&
        onMusicPlayPause != null &&
        onMusicPrevious != null &&
        onMusicNext != null;

    if (!showOverlay) return body;

    return Stack(
      fit: StackFit.expand,
      children: [
        body,
        Positioned(
          left: 16,
          right: 16,
          bottom: 28,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: RestMusicBubble(
              playback: playback!,
              onPlayPause: onMusicPlayPause!,
              onPrevious: onMusicPrevious!,
              onNext: onMusicNext!,
              onStop: onMusicStop,
              onOpen: onOpenMusic,
            ),
          ),
        ),
      ],
    );
  }
}
