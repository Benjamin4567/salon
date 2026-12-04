import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;

import '../models.dart';
import 'calendar_service.dart';
import 'hockey_service.dart';
import 'home_service.dart';
import 'ls_match_service.dart';
import 'nest_music_service.dart';
import 'super_league_service.dart';
import 'weather_service.dart';

/// Données préchargées pendant le splash — le tableau s'affiche déjà rempli.
class BootSeed {
  const BootSeed({
    this.weather,
    this.events = const [],
    this.calendarErrors = const [],
    this.usingDemoCalendar = true,
    this.playback,
    this.roomTemperature,
    this.roomHumidity,
    this.roomTempUpdatedAt,
    this.lsMatches = const [],
    this.hockeyMatches = const [],
    this.nlStandings = const [],
    this.sslStandings = const [],
    this.devicesReady = false,
  });

  final WeatherSnapshot? weather;
  final List<CalendarEvent> events;
  final List<String> calendarErrors;
  final bool usingDemoCalendar;
  final NestPlayback? playback;
  final double? roomTemperature;
  final double? roomHumidity;
  final DateTime? roomTempUpdatedAt;
  final List<LsMatch> lsMatches;
  final List<HockeyMatch> hockeyMatches;
  final List<NlStandingRow> nlStandings;
  final List<NlStandingRow> sslStandings;
  final bool devicesReady;
}

typedef BootStatus = void Function(String message);

/// Attend le réseau, précharge les services, puis mises à jour système.
class BootWarmup {
  BootWarmup(this.config);

  final AppConfig config;

  Future<BootSeed> run(BootStatus onStatus) async {
    if (_underTest) {
      onStatus('Prêt');
      return const BootSeed();
    }

    await _step(onStatus, 'Connexion Internet…', _waitNetwork);

    double? roomTemp;
    double? roomHumidity;
    DateTime? roomTempUpdatedAt;
    var devicesReady = false;
    final home = HomeService(config);

    await _step(onStatus, 'Maison & température…', () async {
      await home.refreshClimate().timeout(const Duration(seconds: 28));
      roomTemp = home.roomTemperature;
      roomHumidity = home.roomHumidity;
      roomTempUpdatedAt = home.roomTempUpdatedAt;
      try {
        await home.refreshStates().timeout(const Duration(seconds: 25));
        devicesReady = true;
      } catch (_) {}
    });

    WeatherSnapshot? weather;
    await _step(onStatus, 'Météo…', () async {
      weather = await WeatherService().fetch(config);
    });

    var events = <CalendarEvent>[];
    var calendarErrors = <String>[];
    var usingDemo = !config.hasCalendars;
    await _step(onStatus, 'Calendrier…', () async {
      final result = await CalendarService().fetchDetailed(config);
      events = result.events;
      calendarErrors = result.errors;
      usingDemo = !config.hasCalendars;
    });

    NestPlayback? playback;
    await _step(onStatus, 'Musique…', () async {
      playback = await NestMusicService(config).status();
    });

    var lsMatches = <LsMatch>[];
    var hockeyMatches = <HockeyMatch>[];
    var nlStandings = <NlStandingRow>[];
    var sslStandings = <NlStandingRow>[];
    await _step(onStatus, 'Sports…', () async {
      final lsSvc = LsMatchService();
      final hockey = HockeyService();
      final ssl = SuperLeagueService();
      await Future.wait([
        () async {
          try {
            lsMatches = await lsSvc.fetch();
          } catch (e) {
            debugPrint('Boot LS: $e');
          }
        }(),
        () async {
          try {
            hockeyMatches = await hockey.fetchFribourgGames();
          } catch (e) {
            debugPrint('Boot hockey: $e');
          }
        }(),
        () async {
          try {
            nlStandings = await hockey.fetchStandings();
          } catch (e) {
            debugPrint('Boot NL: $e');
          }
        }(),
        () async {
          try {
            sslStandings = await ssl.fetchStandings();
          } catch (e) {
            debugPrint('Boot SSL: $e');
          }
        }(),
      ]);
    });

    // apt en dernier — ne bloque pas l’affichage des données.
    await _step(onStatus, 'Mises à jour…', _applyUpdates);

    onStatus('Prêt');
    await Future<void>.delayed(const Duration(milliseconds: 280));

    return BootSeed(
      weather: weather,
      events: events,
      calendarErrors: calendarErrors,
      usingDemoCalendar: usingDemo,
      playback: playback,
      roomTemperature: roomTemp,
      roomHumidity: roomHumidity,
      roomTempUpdatedAt: roomTempUpdatedAt,
      lsMatches: lsMatches,
      hockeyMatches: hockeyMatches,
      nlStandings: nlStandings,
      sslStandings: sslStandings,
      devicesReady: devicesReady,
    );
  }

  Future<void> _step(
    BootStatus onStatus,
    String label,
    Future<void> Function() action,
  ) async {
    onStatus(label);
    try {
      await action().timeout(const Duration(seconds: 50));
    } catch (e, st) {
      debugPrint('BootWarmup [$label]: $e\n$st');
    }
  }

  Future<void> _waitNetwork() async {
    for (var i = 0; i < 60; i++) {
      try {
        final r = await http
            .get(Uri.parse('https://connectivitycheck.gstatic.com/generate_204'))
            .timeout(const Duration(seconds: 3));
        if (r.statusCode == 204 || r.statusCode == 200) return;
      } catch (_) {}
      try {
        final r = await http
            .head(Uri.parse('https://api.open-meteo.com/'))
            .timeout(const Duration(seconds: 3));
        if (r.statusCode < 500) return;
      } catch (_) {}
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
  }

  Future<void> _applyUpdates() async {
    if (!Platform.isLinux) return;
    final script = File('/opt/salon/boot-update.sh');
    if (!await script.exists()) return;

    final result = await Process.run(
      '/bin/bash',
      [script.path],
      runInShell: false,
    ).timeout(const Duration(minutes: 4), onTimeout: () {
      return ProcessResult(0, 124, '', 'timeout');
    });
    if (result.exitCode != 0) {
      debugPrint(
        'boot-update exit ${result.exitCode}: ${result.stderr}'.trim(),
      );
    }
  }
}

bool get _underTest {
  final env = Platform.environment['FLUTTER_TEST'];
  if (env != null && env.isNotEmpty) return true;
  final name = WidgetsBinding.instance.runtimeType.toString();
  return name.contains('TestWidgetsFlutterBinding');
}
