import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;

import '../models.dart';
import 'calendar_service.dart';
import 'home_service.dart';
import 'ls_match_service.dart';
import 'nest_music_service.dart';
import 'party_service.dart';
import 'weather_service.dart';

/// Données préchargées pendant le splash — le tableau s'affiche déjà rempli.
class BootSeed {
  const BootSeed({
    this.weather,
    this.events = const [],
    this.usingDemoCalendar = true,
    this.party,
    this.partyError,
    this.matches = const [],
    this.matchError,
    this.playback,
    this.roomTemperature,
    this.roomHumidity,
    this.roomTempUpdatedAt,
  });

  final WeatherSnapshot? weather;
  final List<CalendarEvent> events;
  final bool usingDemoCalendar;
  final PartySnapshot? party;
  final String? partyError;
  final List<LsMatch> matches;
  final String? matchError;
  final NestPlayback? playback;
  final double? roomTemperature;
  final double? roomHumidity;
  final DateTime? roomTempUpdatedAt;
}

typedef BootStatus = void Function(String message);

/// Attend le réseau, applique les mises à jour, précharge les services.
class BootWarmup {
  BootWarmup(this.config);

  final AppConfig config;

  Future<BootSeed> run(BootStatus onStatus) async {
    // Les tests widget ne doivent pas attendre le réseau / apt.
    if (_underTest) {
      onStatus('Prêt');
      return const BootSeed();
    }

    await _step(onStatus, 'Connexion réseau…', _waitNetwork);

    // Capteur salon dès que le réseau est là (prioritaire au boot / reboot).
    double? roomTemp;
    double? roomHumidity;
    DateTime? roomTempUpdatedAt;
    await _step(onStatus, 'Température salon…', () async {
      final home = HomeService(config);
      await home.refreshClimate().timeout(const Duration(seconds: 28));
      roomTemp = home.roomTemperature;
      roomHumidity = home.roomHumidity;
      roomTempUpdatedAt = home.roomTempUpdatedAt;
    });

    WeatherSnapshot? weather;
    await _step(onStatus, 'Météo…', () async {
      weather = await WeatherService().fetch(config);
    });

    var events = <CalendarEvent>[];
    var usingDemo = !config.hasCalendars;
    await _step(onStatus, 'Calendrier…', () async {
      events = await CalendarService().fetch(config);
      usingDemo = !config.hasCalendars;
    });

    NestPlayback? playback;
    await _step(onStatus, 'Musique…', () async {
      playback = await NestMusicService(config).status();
    });

    PartySnapshot? party;
    String? partyError;
    await _step(onStatus, 'Agenda…', () async {
      try {
        party = await PartyService().fetch(config);
      } catch (e) {
        partyError = '$e'.replaceFirst('Bad state: ', '');
      }
    });

    List<LsMatch> matches = const [];
    String? matchError;
    await _step(onStatus, 'Matchs…', () async {
      try {
        matches = await LsMatchService().fetch();
      } catch (e) {
        matchError = '$e';
      }
    });

    // Après les services : un apt long ne doit pas bloquer les lampes.
    await _step(onStatus, 'Mises à jour…', _applyUpdates);

    onStatus('Prêt');
    await Future<void>.delayed(const Duration(milliseconds: 350));

    return BootSeed(
      weather: weather,
      events: events,
      usingDemoCalendar: usingDemo,
      party: party,
      partyError: partyError,
      matches: matches,
      matchError: matchError,
      playback: playback,
      roomTemperature: roomTemp,
      roomHumidity: roomHumidity,
      roomTempUpdatedAt: roomTempUpdatedAt,
    );
  }

  Future<void> _step(
    BootStatus onStatus,
    String label,
    Future<void> Function() action,
  ) async {
    onStatus(label);
    try {
      await action().timeout(const Duration(seconds: 45));
    } catch (e, st) {
      debugPrint('BootWarmup [$label]: $e\n$st');
    }
  }

  Future<void> _waitNetwork() async {
    for (var i = 0; i < 40; i++) {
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
