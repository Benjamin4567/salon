import 'package:flutter/material.dart';

import '../models.dart';
import '../services/nest_music_service.dart';
import '../services/swiss_national_service.dart';
import 'rest_classic_screen.dart';

/// Écran de veille classique (horloge, agenda, météo).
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
    this.onExit,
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
  final SwissNationalLiveMatch? swissLive;
  final List<AlpineSkiRace> skiLive;
  final VoidCallback? onExit;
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
  Widget build(BuildContext context) {
    return GestureDetector(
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
        dayContext: dayContext,
        presencePlace: presencePlace,
        playback: playback,
        leaveAt: leaveAt,
        leaveHomeLabel: leaveHomeLabel,
        showClimate: showClimate,
        showWeather: showWeather,
        showNextEvent: showNextEvent,
        showSnow: showSnow,
        wallpaperId: wallpaperId,
        lsMatches: lsMatches,
        hockeyMatches: hockeyMatches,
        swissLive: swissLive,
        skiLive: skiLive,
        onMusicPlayPause: onMusicPlayPause,
        onMusicPrevious: onMusicPrevious,
        onMusicNext: onMusicNext,
        onMusicStop: onMusicStop,
        onOpenMusic: onOpenMusic,
        onLyricsFullscreen: onLyricsFullscreen,
        onOpenWeather: onOpenWeather,
        onOpenAgenda: onOpenAgenda,
        onOpenSports: onOpenSports,
        onOpenLiveLs: onOpenLiveLs,
        onOpenLiveHockey: onOpenLiveHockey,
        onOpenLiveSwiss: onOpenLiveSwiss,
        onOpenLiveSki: onOpenLiveSki,
        onOpenServices: onOpenServices,
        serviceAlert: serviceAlert,
        serviceDownNames: serviceDownNames,
      ),
    );
  }
}
