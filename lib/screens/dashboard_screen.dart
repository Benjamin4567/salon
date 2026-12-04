import 'dart:async';

import 'package:flutter/material.dart';

import '../models.dart';
import '../services/adguard_health_service.dart';
import '../services/agenda_helpers.dart';
import '../services/backlight_service.dart';
import '../services/boot_warmup.dart';
import '../services/brief_store.dart';
import '../services/calendar_service.dart';
import '../services/config_controller.dart';
import '../services/email_alert_service.dart';
import '../services/grades_service.dart';
import '../services/home_service.dart';
import '../services/ls_match_service.dart';
import '../services/nest_music_service.dart';
import '../services/party_service.dart';
import '../services/runtime_controller.dart';
import '../services/system_health.dart';
import '../services/system_service.dart';
import '../services/weather_service.dart';
import '../theme.dart';
import '../widgets/adguard_down_overlay.dart';
import '../widgets/calendar_panel.dart';
import '../widgets/chrome.dart';
import '../widgets/clock_panel.dart';
import '../widgets/dashboard_chrome.dart';
import '../widgets/agenda_month_page.dart';
import '../widgets/dash_pages.dart';
import '../widgets/day_strip.dart';
import '../widgets/grades_sheet.dart';
import '../widgets/home_panel.dart';
import '../widgets/lausanne_sport_page.dart';
import '../widgets/local_settings_sheet.dart';
import '../widgets/morning_brief_sheet.dart';
import '../widgets/music_bar.dart';
import '../widgets/music_page.dart';
import '../widgets/photo_backdrop.dart';
import '../widgets/room_climate_panel.dart';
import '../widgets/system_control_sheet.dart';
import '../widgets/weather_panel.dart';
import '../widgets/zigbee_gateway_page.dart';
import 'rest_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.controller,
    required this.runtime,
    this.seed,
  });

  final ConfigController controller;
  final RuntimeController runtime;
  final BootSeed? seed;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _weather = WeatherService();
  final _calendar = CalendarService();
  final _party = PartyService();
  final _grades = GradesService();
  final _ls = LsMatchService();
  final _backlight = BacklightService();
  final _system = SystemService();
  late NestMusicService _music;
  late AdGuardHealthService _adguard;
  late EmailAlertService _emailAlerts;

  late HomeService _home;
  late DateTime _now;
  Timer? _tick;
  Timer? _idle;
  Timer? _refresh;
  Timer? _deviceSync;
  Timer? _climateSync;
  Timer? _liveMatchSync;
  Timer? _musicPoll;
  Timer? _adguardPoll;
  Timer? _bindWatchdog;

  WeatherSnapshot? _weatherData;
  DateTime? _weatherFetchedAt;
  DateTime? _eventsFetchedAt;
  List<CalendarEvent> _events = const [];
  PartySnapshot? _partyData;
  String? _partyError;
  List<LsMatch> _matches = const [];
  String? _matchError;
  LsMatch? _todayMatch;
  bool _resting = false;
  bool _doNotDisturb = false;
  bool _blackout = false;
  bool _blackoutPeek = false; // réveil tactile temporaire pendant blackout
  Timer? _blackoutPeekTimer;
  bool _usingDemoCalendar = true;
  String? _busyDeviceId;
  String? _deviceError;
  bool _systemMenuOpen = false;
  bool _settingsOpen = false;
  DashPage _dashPage = DashPage.home;
  MorningBrief? _morningBrief;
  String? _cachedLeaveAt;
  bool _briefShowing = false;
  double _topPull = 0;
  bool _pullingFromTop = false;
  bool _brightnessDrag = false;
  double _brightnessDragAcc = 0;
  DateTime? _lastTapAt;
  SystemHealth? _health;
  NestPlayback? _playback;
  bool _musicBusy = false;
  double _screenBrightness = 1.0;
  bool _brightnessManual = false;
  AdGuardHealth? _adguardHealth;
  int _adguardFailStreak = 0;
  bool _awaitingAdguardEnable = false;

  /// Hors ligne après 2 échecs (DNS ou API) ; protection off dès confirmation.
  AdGuardAlertKind get _adguardAlert {
    if (!_adguard.enabled) return AdGuardAlertKind.none;
    final h = _adguardHealth;
    if (h == null) return AdGuardAlertKind.none;
    if (h.anyDown) {
      // 1er échec déjà visible après 2 polls (anti faux-positif Wi‑Fi).
      return _adguardFailStreak >= 2
          ? AdGuardAlertKind.down
          : AdGuardAlertKind.none;
    }
    if (h.anyProtectionOff) return AdGuardAlertKind.protectionOff;
    return AdGuardAlertKind.none;
  }

  bool get _adguardAlertActive => _adguardAlert != AdGuardAlertKind.none;

  AppConfig get _config => widget.controller.config;

  @override
  void initState() {
    super.initState();
    _home = HomeService(_config);
    _music = NestMusicService(
      _config,
      onRememberNestId: (id, {String? name}) async {
        final nameTrim = (name ?? '').trim();
        final sameId = _config.spotifyNestDeviceId == id;
        final sameName =
            nameTrim.isEmpty || _config.nestDeviceName.trim() == nameTrim;
        if (sameId && sameName) return;
        await widget.controller.replace(
          _config.copyWith(
            spotifyNestDeviceId: id,
            nestDeviceName:
                nameTrim.isNotEmpty ? nameTrim : _config.nestDeviceName,
          ),
        );
      },
    );
    _adguard = AdGuardHealthService(_config);
    _emailAlerts = EmailAlertService(_config);
    _now = DateTime.now();
    final seed = widget.seed;
    if (seed != null) {
      _weatherData = seed.weather;
      _events = seed.events;
      _usingDemoCalendar = seed.usingDemoCalendar;
      _partyData = seed.party;
      _partyError = seed.partyError;
      _matches = seed.matches;
      _matchError = seed.matchError;
      _todayMatch = _pickTodayMatch(seed.matches);
      _playback = seed.playback;
      if (seed.weather != null) _weatherFetchedAt = DateTime.now();
      if (seed.events.isNotEmpty) _eventsFetchedAt = DateTime.now();
      if (seed.roomTemperature != null) {
        _home.roomTemperature = seed.roomTemperature;
        _home.roomHumidity = seed.roomHumidity;
        _home.roomTempUpdatedAt = seed.roomTempUpdatedAt;
        _home.roomTempError = null;
      }
    } else {
      _usingDemoCalendar = !_config.hasCalendars;
    }
    widget.controller.addListener(_onConfigChanged);
    _bindRuntime();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _now = DateTime.now());
      unawaited(_applyNightDim());
      unawaited(_applyBlackout());
      _pollPendingRemote();
      _publishRuntime();
    });
    _armIdle();
    unawaited(_boot());
    _restartPeriodicTimers();
    // Capteur : toujours un refresh frais au démarrage (même si seed présent).
    unawaited(_syncClimate());
    unawaited(_refreshTodayMatch());
    unawaited(_prefetchBriefLeave());
    unawaited(_pollAdguard());
    _bindWatchdog = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted) return;
      if (!widget.runtime.bound) {
        _bindRuntime();
      }
    });
  }

  void _restartPeriodicTimers() {
    _deviceSync?.cancel();
    _climateSync?.cancel();
    _liveMatchSync?.cancel();
    _musicPoll?.cancel();
    _adguardPoll?.cancel();
    _refresh?.cancel();
    _deviceSync = Timer.periodic(
      Duration(minutes: _config.deviceSyncMinutes.clamp(1, 30)),
      (_) {
        if (_blackout) return;
        unawaited(_syncDevices(includeClimate: false));
      },
    );
    // Capteur salon : indépendant des lampes et du blackout.
    _climateSync = Timer.periodic(
      Duration(minutes: _config.climateRefreshMinutes.clamp(1, 60)),
      (_) => unawaited(_syncClimate()),
    );
    // Score live : toutes les 45 s le jour de match (fenêtre -1h → +3h).
    _liveMatchSync = Timer.periodic(const Duration(seconds: 45), (_) {
      if (_shouldPollLiveMatch) unawaited(_refreshTodayMatch());
    });
    _musicPoll = Timer.periodic(
      Duration(seconds: _config.musicPollSeconds.clamp(2, 60)),
      (_) {
        unawaited(_pollMusic());
      },
    );
    _adguardPoll = Timer.periodic(
      Duration(seconds: _config.adguardCheckSeconds.clamp(5, 120)),
      (_) => unawaited(_pollAdguard()),
    );
    _refresh = Timer.periodic(
      Duration(minutes: _config.dataRefreshMinutes.clamp(1, 60)),
      (_) {
        unawaited(_reload());
        unawaited(_refreshBriefCache());
      },
    );
  }

  Future<void> _pollAdguard() async {
    if (!mounted) return;
    _adguard.updateConfig(_config);
    _emailAlerts.updateConfig(_config);
    if (!_adguard.enabled) {
      if (_adguardFailStreak != 0 || _adguardHealth != null) {
        setState(() {
          _adguardFailStreak = 0;
          _adguardHealth = null;
          _awaitingAdguardEnable = false;
        });
      }
      return;
    }
    try {
      final h = await _adguard.probe();
      if (!mounted) return;
      final wasAlert = _adguardAlertActive;
      setState(() {
        _adguardHealth = h;
        _adguardFailStreak =
            h.anyDown ? (_adguardFailStreak + 1).clamp(0, 20) : 0;
        if (!h.anyProtectionOff) _awaitingAdguardEnable = false;
      });
      // Alerte qui apparaît : allume l’écran même en veille / blackout.
      if (!wasAlert && _adguardAlertActive) {
        _blackoutPeekTimer?.cancel();
        setState(() {
          _blackoutPeek = true;
          _doNotDisturb = false;
        });
        unawaited(_backlight.setRatio(1.0));
      }
      unawaited(
        _emailAlerts.maybeNotifyAdGuard(kind: _adguardAlert, health: h),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _adguardFailStreak = (_adguardFailStreak + 1).clamp(0, 20);
        _adguardHealth = AdGuardHealth(
          endpoints: [
            AdGuardEndpointHealth(
              role: 'primaire',
              host: _config.adguardHost,
              httpPort: _config.adguardHttpPort,
              reachable: false,
              detail: 'Contrôle AdGuard impossible',
            ),
          ],
          checkedAt: DateTime.now(),
        );
      });
    }
  }

  void _requestAdguardEnable() {
    final h = _adguardHealth;
    if (h == null) return;
    final targets = h.protectionOffHosts;
    if (targets.isEmpty) return;
    final hosts = targets
        .map(
          (e) => {
            'role': e.role,
            'host': e.host,
            'httpPort': e.httpPort,
          },
        )
        .toList();
    final names = targets.map((e) => '${e.role} ${e.host}').join(', ');
    widget.runtime.requestPendingAction(
      type: 'enable_adguard_protection',
      label: 'Réactiver la protection AdGuard ($names)',
      payload: {'hosts': hosts},
      ttl: const Duration(minutes: 3),
    );
    setState(() => _awaitingAdguardEnable = true);
    _publishRuntime();
  }

  bool get _shouldPollLiveMatch {
    final m = _todayMatch;
    if (m == null || !m.isToday) return false;
    if (m.isLive) return true;
    final now = DateTime.now();
    final start = m.date.subtract(const Duration(hours: 1));
    final end = m.date.add(const Duration(hours: 3));
    return !now.isBefore(start) && !now.isAfter(end);
  }

  LsMatch? _pickTodayMatch(List<LsMatch> matches) {
    final now = DateTime.now();
    for (final m in matches) {
      if (m.date.year == now.year &&
          m.date.month == now.month &&
          m.date.day == now.day) {
        return m;
      }
    }
    return _todayMatch?.isToday == true ? _todayMatch : null;
  }

  Future<void> _refreshTodayMatch() async {
    try {
      final today = await _ls.fetchTodayMatch();
      if (!mounted) return;
      setState(() {
        if (today != null) {
          _todayMatch = today;
          // Garde la liste dashboard à jour si le match y figure.
          final i = _matches.indexWhere((m) => m.id != null && m.id == today.id);
          if (i >= 0) {
            final next = [..._matches];
            next[i] = today;
            _matches = next;
          }
        } else {
          _todayMatch = _pickTodayMatch(_matches);
        }
      });
    } catch (e) {
      debugPrint('LS today: $e');
    }
  }

  void _bindRuntime() {
    widget.runtime.bind(
      owner: this,
      setBrightness: (ratio) async {
        if (!mounted) {
          throw StateError('Tableau en cours de rechargement');
        }
        setState(() {
          _brightnessManual = true;
          _screenBrightness = ratio;
          _resting = false;
        });
        await _backlight.setRatio(ratio);
        _armIdle();
        _publishRuntime();
      },
      setResting: (on) async {
        if (!mounted) {
          throw StateError('Tableau en cours de rechargement');
        }
        setState(() => _resting = on);
        if (!on) _armIdle();
        _publishRuntime();
      },
      setDnd: (on) async {
        if (!mounted) {
          throw StateError('Tableau en cours de rechargement');
        }
        setState(() {
          _doNotDisturb = on;
          if (!on) _brightnessManual = false;
        });
        await _applyNightDim();
        _publishRuntime();
      },
      powerOff: () => _system.powerOff(),
      reboot: () => _system.reboot(),
      restartApp: () => _system.restartApp(),
      setDevice: (id, on) async {
        if (!mounted) {
          throw StateError('Tableau en cours de rechargement');
        }
        setState(() {
          _busyDeviceId = id;
          _deviceError = null;
        });
        try {
          await _home.setOn(id, on);
          if (!mounted) return;
          setState(() => _busyDeviceId = null);
          _publishRuntime();
        } catch (error) {
          if (!mounted) rethrow;
          setState(() {
            _busyDeviceId = null;
            _deviceError =
                'Impossible pour le moment — ${error.toString().replaceFirst('Bad state: ', '')}';
          });
          rethrow;
        }
      },
      runScene: (scene) async {
        if (!mounted) {
          throw StateError('Tableau en cours de rechargement');
        }
        setState(() {
          _busyDeviceId = 'scene';
          _deviceError = null;
        });
        try {
          final active = await _home.toggleScene(scene);
          await _applySceneExtras(scene, active);
          if (!mounted) return;
          setState(() => _busyDeviceId = null);
          _publishRuntime();
        } catch (error) {
          if (!mounted) rethrow;
          setState(() {
            _busyDeviceId = null;
            _deviceError =
                'Scène: ${error.toString().replaceFirst('Bad state: ', '')}';
          });
          rethrow;
        }
      },
      musicPlayToggle: () => _musicAction(
        () => _music.playToggle(currentlyPlaying: _playback?.playing),
        blockUi: false,
      ),
      musicNext: () => _musicAction(_music.next, blockUi: false),
      musicPrevious: () => _musicAction(_music.previous, blockUi: false),
      musicStart: () => _musicAction(
        _music.startMusic,
        message: 'Spotify…',
      ),
      musicStop: () => _musicAction(_music.stop, blockUi: false),
      musicVolume: (ratio) =>
          _musicAction(() => _music.setVolume(ratio), blockUi: false),
    );
    _publishRuntime();
  }

  void _publishRuntime() {
    final devices = _home.controllableDevices
        .map((d) => RuntimeDeviceSnapshot.fromHome(d, _home.lightState(d.id)))
        .toList();
    widget.runtime.publish(
      resting: _resting,
      doNotDisturb: _doNotDisturb,
      brightness: _screenBrightness,
      backlightAvailable: _backlight.available,
      blackout: _blackout && !_blackoutPeek,
      presencePlace: _config.presencePlace,
      presenceUpdatedAt: _config.presenceUpdatedAt,
      presenceMode: _config.presenceMode,
      playback: _playback,
      musicBusy: _musicBusy,
      activeScene: _home.activeScene?.name,
      clearActiveScene: _home.activeScene == null,
      roomTemperature: _home.roomTemperature,
      roomHumidity: _home.roomHumidity,
      roomTempError: _home.roomTempError,
      clearRoomTempError: _home.roomTempError == null,
      roomBatteryState: _home.roomBatteryState,
      roomBatteryPercent: _home.roomBatteryPercent,
      roomBatteryAlert: _home.roomBatteryAlert,
      clearRoomBatteryAlert: _home.roomBatteryAlert == null,
      health: _health,
      devices: devices,
    );
  }

  void _onConfigChanged() {
    _home.updateConfig(_config);
    _music.updateConfig(_config);
    _adguard.updateConfig(_config);
    _restartPeriodicTimers();
    unawaited(_pollAdguard());
    unawaited(_applyNightDim());
    unawaited(_reload());
    if (mounted) setState(() {});
  }

  Future<void> _syncClimate() async {
    if (!mounted) return;
    try {
      await _home.refreshClimate();
      if (!mounted) return;
      setState(() {});
      _publishRuntime();
    } catch (error) {
      debugPrint('Sync climat: $error');
    }
  }

  Future<void> _syncDevices({bool includeClimate = true}) async {
    if (!mounted || _busyDeviceId != null || _home.busyLock) return;
    try {
      if (includeClimate) {
        await _home.refreshClimate();
        if (!mounted) return;
        setState(() {});
        _publishRuntime();
      }

      await _home.refreshStates();
      if (!mounted) return;
      final offline = _home.offlineBanner;
      setState(() {
        if (offline != null) {
          _deviceError = offline;
        } else if (_deviceError != null &&
            (_deviceError!.contains('hors ligne') ||
                _deviceError!.contains('Hors ligne'))) {
          _deviceError = null;
        }
      });
      _publishRuntime();
    } catch (error) {
      debugPrint('Sync lampes: $error');
    }
  }

  Future<void> _refreshHealth() async {
    try {
      final h = await SystemHealth.probe();
      if (mounted) {
        setState(() => _health = h);
        _publishRuntime();
      }
    } catch (_) {}
  }

  Future<void> _pollMusic() async {
    if (!mounted || _musicBusy) return;
    try {
      final p = await _music.status();
      if (mounted) {
        setState(() => _playback = p);
        _publishRuntime();
      }
    } catch (_) {}
  }

  /// Nest + luminosité associés aux scènes.
  Future<void> _applySceneExtras(HomeScene scene, HomeScene? active) async {
    if (active == HomeScene.dodo) {
      setState(() => _doNotDisturb = true);
      await _applyNightDim();
      try {
        await _music.stop();
      } catch (_) {}
    } else if (scene == HomeScene.dodo && active == null) {
      setState(() => _doNotDisturb = false);
      await _applyNightDim();
    } else if (active == HomeScene.soir) {
      try {
        await _music.setVolume(0.25);
      } catch (_) {}
      if (!_brightnessManual) {
        setState(() => _screenBrightness = 0.45);
        await _backlight.setRatio(0.45);
      }
    } else if (active == HomeScene.fete) {
      try {
        await _music.setVolume(0.7);
      } catch (_) {}
      setState(() {
        _brightnessManual = true;
        _screenBrightness = 1.0;
        _doNotDisturb = false;
      });
      await _backlight.setRatio(1.0);
    }
    unawaited(_pollMusic());
  }

  Future<void> _leaveHome() async {
    setState(() {
      _busyDeviceId = 'leave';
      _deviceError = null;
    });
    try {
      await _home.leaveHome();
      try {
        await _music.stop();
      } catch (_) {}
      await widget.controller.replace(
        _config.copyWith(
          presencePlace: 'Dehors',
          presenceUpdatedAt: DateTime.now().toUtc().toIso8601String(),
          presenceMode: _config.presenceMode == 'disabled'
              ? 'disabled'
              : _config.presenceMode,
        ),
      );
      if (!mounted) return;
      setState(() => _busyDeviceId = null);
      _publishRuntime();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busyDeviceId = null;
        _deviceError =
            'Je pars: ${error.toString().replaceFirst('Bad state: ', '')}';
      });
    }
  }

  Future<void> _arriveHome() async {
    setState(() {
      _busyDeviceId = 'arrive';
      _deviceError = null;
    });
    try {
      await _home.arriveHome();
      final label = _config.homeLabel.trim().isEmpty
          ? 'Maison'
          : _config.homeLabel.trim();
      await widget.controller.replace(
        _config.copyWith(
          presencePlace: label,
          presenceUpdatedAt: DateTime.now().toUtc().toIso8601String(),
          presenceMode: _config.presenceMode == 'disabled'
              ? 'disabled'
              : _config.presenceMode,
        ),
      );
      if (!mounted) return;
      setState(() => _busyDeviceId = null);
      _publishRuntime();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busyDeviceId = null;
        _deviceError =
            'Je rentre: ${error.toString().replaceFirst('Bad state: ', '')}';
      });
    }
  }

  LsMatch? get _nextUpcomingMatch {
    final now = DateTime.now();
    for (final m in _matches) {
      if (m.isToday) continue;
      if (m.date.isAfter(now)) return m;
    }
    return null;
  }

  Future<void> _nudgeBrightness(double delta) async {
    _brightnessManual = true;
    final next = (_screenBrightness + delta).clamp(0.08, 1.0);
    setState(() => _screenBrightness = next);
    await _backlight.setRatio(next);
    _publishRuntime();
  }

  Future<void> _toggleDndGesture() async {
    setState(() {
      _doNotDisturb = !_doNotDisturb;
      if (!_doNotDisturb) _brightnessManual = false;
    });
    await _applyNightDim();
    _publishRuntime();
  }

  Future<void> _musicAction(
    Future<void> Function() action, {
    String message = 'Spotify…',
    bool blockUi = true,
    bool pollAfter = true,
  }) async {
    if (!mounted) return;
    // Pas de showDialog : plante Navigator (!_debugLocked).
    // blockUi=false pour pause/next/volume → UI reste fluide.
    if (blockUi) {
      setState(() => _musicBusy = true);
      _publishRuntime();
    }
    try {
      await action();
      if (pollAfter) {
        // Laisse Spotify propager (évite d’écraser l’UI optimiste trop tôt).
        await Future<void>.delayed(const Duration(milliseconds: 350));
        await _pollMusic();
      }
    } catch (e) {
      if (mounted) {
        final prev = _playback;
        setState(() {
          _playback = (prev ??
                  NestPlayback(
                    playing: false,
                    deviceName: _config.nestDeviceName,
                  ))
              .copyWith(
            error: '$e'.replaceFirst('Bad state: ', ''),
          );
        });
        _publishRuntime();
      }
    } finally {
      if (mounted && blockUi) {
        setState(() => _musicBusy = false);
        _publishRuntime();
      }
    }
  }

  void _optimisticPlayback(NestPlayback Function(NestPlayback current) edit) {
    final prev = _playback;
    if (prev == null || !mounted) return;
    setState(() => _playback = edit(prev).copyWith(clearError: true));
    _publishRuntime();
  }

  /// Sortie de veille directe vers la page musique (sans brief).
  void _openMusicFromRest() {
    if (!mounted) return;
    if (_blackout && !_blackoutPeek) {
      _peekFromBlackout();
    }
    setState(() {
      _dashPage = DashPage.music;
      _resting = false;
    });
    _publishRuntime();
    _armIdle();
  }

  Future<void> _boot() async {
    await _backlight.discover();
    if (_backlight.available) {
      _screenBrightness = _backlight.ratio;
      // Au démarrage, pousse au max sauf si on est clairement en nuit.
      final hour = DateTime.now().hour;
      final night =
          hour >= _config.nightDimHour || hour < _config.morningHour;
      if (!night) {
        _screenBrightness = 1.0;
        await _backlight.setMax();
      } else {
        await _applyNightDim();
      }
    } else {
      await _applyNightDim();
    }
    await _applyBlackout();
    // Prefetch déjà fait pendant le splash — évite un flash vide.
    if (widget.seed == null) {
      await _reload();
    }
    // Température : refresh forcé au boot / redémarrage app (pas seulement le seed).
    await _syncClimate();
    unawaited(_syncDevices(includeClimate: false));
    unawaited(_refreshTodayMatch());
    unawaited(_refreshBriefCache());
  }

  Future<void> _reload() async {
    try {
      final weather = await _weather.fetch(_config);
      if (mounted) {
        setState(() {
          _weatherData = weather;
          _weatherFetchedAt = DateTime.now();
        });
      }
    } catch (error) {
      debugPrint('Météo: $error');
    }
    try {
      final events = await _calendar.fetch(_config);
      if (mounted) {
        setState(() {
          _events = events;
          _usingDemoCalendar = !_config.hasCalendars;
          _eventsFetchedAt = DateTime.now();
        });
      }
    } catch (error) {
      debugPrint('Calendrier: $error');
    }
    try {
      final party = await _party.fetch(_config);
      if (mounted) {
        setState(() {
          _partyData = party;
          _partyError = null;
        });
      }
    } catch (error) {
      debugPrint('Fête: $error');
      if (mounted) {
        setState(() => _partyError = '$error');
      }
    }
    try {
      final matches = await _ls.fetch();
      if (mounted) {
        setState(() {
          _matches = matches;
          _matchError = null;
          _todayMatch = _pickTodayMatch(matches) ?? _todayMatch;
        });
      }
      unawaited(_refreshTodayMatch());
    } catch (error) {
      debugPrint('LS matchs: $error');
      if (mounted) {
        setState(() => _matchError = '$error');
      }
    }
  }

  Future<void> _applyNightDim() async {
    if (_blackout && !_blackoutPeek) {
      await _backlight.setOff();
      return;
    }
    if (_brightnessManual) {
      await _backlight.setRatio(_screenBrightness);
      return;
    }
    final hour = DateTime.now().hour;
    final night = hour >= _config.nightDimHour || hour < _config.morningHour;
    final ratio = _doNotDisturb
        ? _config.dndBrightness
        : night
            ? _config.nightDimBrightness
            : _config.dayBrightness;
    _screenBrightness = ratio;
    await _backlight.setRatio(ratio);
  }

  Future<void> _applyBlackout() async {
    final active = _config.isBlackoutActive(_now);
    if (active == _blackout) {
      if (active && !_blackoutPeek) {
        await _backlight.setOff();
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _blackout = active;
      if (active) {
        _resting = true;
        _blackoutPeek = false;
      }
    });
    if (active) {
      await _backlight.setOff();
    } else {
      _blackoutPeekTimer?.cancel();
      _blackoutPeek = false;
      await _applyNightDim();
    }
    _publishRuntime();
  }

  void _peekFromBlackout() {
    if (!_blackout) return;
    _blackoutPeekTimer?.cancel();
    setState(() {
      _blackoutPeek = true;
      _resting = false;
    });
    unawaited(_applyNightDim());
    _blackoutPeekTimer = Timer(
      Duration(seconds: _config.blackoutPeekSeconds.clamp(3, 120)),
      () {
        if (!mounted || !_blackout) return;
        setState(() {
          _blackoutPeek = false;
          _resting = true;
        });
        unawaited(_backlight.setOff());
        _publishRuntime();
      },
    );
  }

  void _armIdle() {
    _idle?.cancel();
    _idle = Timer(Duration(seconds: _config.idleSeconds), () {
      if (!mounted) return;
      if (_blackout && !_blackoutPeek) return;
      setState(() => _resting = true);
      _publishRuntime();
      if (_blackout) {
        setState(() => _blackoutPeek = false);
        unawaited(_backlight.setOff());
      }
    });
  }

  void _wake() {
    if (_briefShowing || _awaitingSettingsUnlock) return;
    final fromSleep = _resting || (_blackout && !_blackoutPeek);
    if (_blackout && !_blackoutPeek) {
      _peekFromBlackout();
    }
    if (fromSleep) {
      // Brief au-dessus de la veille (on ne quitte le repos qu’après OK).
      unawaited(_wakeWithOptionalBrief());
      return;
    }
    _armIdle();
  }

  Future<void> _wakeWithOptionalBrief() async {
    await _showMorningBrief();
    if (!mounted) return;
    if (_briefShowing) {
      // Garde l’écran de veille sous le brief.
      _armIdle();
      return;
    }
    if (_resting) {
      setState(() => _resting = false);
      _publishRuntime();
    }
    _armIdle();
  }

  Future<void> _refreshBriefCache() async {
    try {
      final brief = await BriefStore.load();
      if (!mounted || brief == null) return;
      final todayKey =
          '${_now.year.toString().padLeft(4, '0')}-${_now.month.toString().padLeft(2, '0')}-${_now.day.toString().padLeft(2, '0')}';
      if (brief.date != todayKey) return;
      setState(() => _morningBrief = brief);
    } catch (_) {}
  }

  Future<void> _showMorningBrief({bool force = false}) async {
    if (!mounted || _briefShowing || _systemMenuOpen || _settingsOpen) return;
    if (!_config.briefEnabled && !force) return;
    if (!force && !_config.autoShowMorningBrief) return;
    final now = DateTime.now();
    if (!force &&
        (now.hour < 5 || now.hour >= _config.briefMorningEndHour)) {
      return;
    }

    final todayKey =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    if (!force) {
      final already = await BriefStore.lastShownDate();
      if (already == todayKey) return;
    }

    var brief = await BriefStore.load();
    final freshEnough = brief != null &&
        brief.date == todayKey &&
        (brief.updatedAt == null ||
            now.difference(brief.updatedAt!).inHours < 18);
    if (!freshEnough) {
      brief = BriefStore.buildLocalFallback(
        config: _config,
        events: _events,
        weather: _weatherData,
        now: now,
      );
    }

    if (!mounted || brief == null) return;
    if (!force) await BriefStore.markShown(now);
    final shown = brief;
    setState(() {
      _morningBrief = shown;
      final leave = shown.leaveAt?.trim();
      if (leave != null && leave.isNotEmpty) {
        _cachedLeaveAt = leave;
      }
      _briefShowing = true;
    });
  }

  Future<void> _prefetchBriefLeave() async {
    try {
      final brief = await BriefStore.load();
      if (!mounted || brief == null) return;
      final todayKey =
          '${_now.year}-${_now.month.toString().padLeft(2, '0')}-${_now.day.toString().padLeft(2, '0')}';
      if (brief.date != todayKey) return;
      final leave = brief.leaveAt?.trim();
      if (leave == null || leave.isEmpty) return;
      setState(() => _cachedLeaveAt = leave);
    } catch (_) {}
  }

  List<CalendarEvent> _todayEvents(List<CalendarEvent> events, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final list = events.where((e) {
      final d = DateTime(e.start.year, e.start.month, e.start.day);
      return d == today || (e.allDay && !e.start.isBefore(today));
    }).toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    return list;
  }

  List<CalendarEvent> _upcomingAfterNext(
    List<CalendarEvent> events,
    DateTime now,
  ) {
    final next = AgendaHelpers.nextEvent(events, now);
    if (next == null) return const [];
    final rest = events
        .where((e) => e.start.isAfter(next.start) && e.start.isAfter(now))
        .toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    return rest.take(1).toList();
  }

  void _closeMorningBrief() {
    setState(() {
      _briefShowing = false;
      _morningBrief = null;
      _resting = false;
    });
    _publishRuntime();
    _armIdle();
  }

  void _openSystemMenu() {
    if (_briefShowing || _awaitingSettingsUnlock) return;
    setState(() {
      _systemMenuOpen = true;
      _topPull = 0;
      _pullingFromTop = false;
      _resting = false;
    });
    _publishRuntime();
    unawaited(_refreshHealth());
    _armIdle();
  }

  bool _awaitingSettingsUnlock = false;

  void _requestSettingsUnlock() {
    widget.runtime.requestPendingAction(
      type: 'open_settings',
      label: 'Ouvrir les réglages du tableau',
    );
    setState(() {
      _systemMenuOpen = false;
      _awaitingSettingsUnlock = true;
      _resting = false;
    });
    _publishRuntime();
    _armIdle();
  }

  void _cancelSettingsUnlock() {
    widget.runtime.clearPendingAction();
    setState(() => _awaitingSettingsUnlock = false);
    _publishRuntime();
  }

  void _pollPendingRemote() {
    final p = widget.runtime.pendingAction;
    if (!_awaitingSettingsUnlock && !_awaitingAdguardEnable) return;
    if (p == null || p.isExpired) {
      widget.runtime.clearPendingAction();
      if (mounted) {
        setState(() {
          _awaitingSettingsUnlock = false;
          _awaitingAdguardEnable = false;
        });
      }
      return;
    }
    if (p.decision == PendingActionDecision.denied) {
      widget.runtime.clearPendingAction();
      if (mounted) {
        setState(() {
          if (p.type == 'open_settings') _awaitingSettingsUnlock = false;
          if (p.type == 'enable_adguard_protection') {
            _awaitingAdguardEnable = false;
          }
        });
      }
      return;
    }
    if (p.decision != PendingActionDecision.approved) return;

    if (p.type == 'open_settings' && _awaitingSettingsUnlock) {
      widget.runtime.clearPendingAction();
      if (!mounted) return;
      setState(() {
        _awaitingSettingsUnlock = false;
        _settingsOpen = true;
        _resting = false;
      });
      _publishRuntime();
      return;
    }

    if (p.type == 'enable_adguard_protection' && _awaitingAdguardEnable) {
      final payload = Map<String, dynamic>.from(p.payload);
      widget.runtime.clearPendingAction();
      if (mounted) setState(() => _awaitingAdguardEnable = false);
      unawaited(_applyAdguardEnable(payload));
    }
  }

  Future<void> _applyAdguardEnable(Map<String, dynamic> payload) async {
    final raw = payload['hosts'];
    final list = raw is List ? raw : const [];
    for (final item in list) {
      if (item is! Map) continue;
      final host = (item['host'] as String? ?? '').trim();
      final port = (item['httpPort'] as num?)?.toInt() ?? 80;
      if (host.isEmpty) continue;
      try {
        await _adguard.enableProtection(host: host, httpPort: port);
      } catch (_) {
        // Continue les autres hôtes.
      }
    }
    await _pollAdguard();
  }

  void _closeSystemMenu() {
    setState(() {
      _systemMenuOpen = false;
      _topPull = 0;
      _pullingFromTop = false;
    });
    _armIdle();
  }

  Future<void> _powerOff() async {
    final ok = await confirmSystemAction(
      context,
      title: 'Éteindre',
      message: 'Éteindre le Raspberry Pi ?',
    );
    if (!ok || !mounted) return;
    try {
      await _system.powerOff();
    } catch (e) {
      if (mounted) {
        setState(() => _deviceError = 'Extinction: $e');
        _closeSystemMenu();
      }
    }
  }

  Future<void> _reboot() async {
    final ok = await confirmSystemAction(
      context,
      title: 'Redémarrer',
      message: 'Redémarrer le Raspberry Pi ?',
    );
    if (!ok || !mounted) return;
    try {
      await _system.reboot();
    } catch (e) {
      if (mounted) {
        setState(() => _deviceError = 'Redémarrage: $e');
        _closeSystemMenu();
      }
    }
  }

  Future<void> _restartApp() async {
    final ok = await confirmSystemAction(
      context,
      title: 'Relancer l’app',
      message: 'Redémarrer uniquement le tableau Salon ?',
    );
    if (!ok || !mounted) return;
    try {
      await _system.restartApp();
    } catch (e) {
      if (mounted) {
        setState(() => _deviceError = 'Relance app: $e');
        _closeSystemMenu();
      }
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onConfigChanged);
    widget.runtime.unbind(this);
    _blackoutPeekTimer?.cancel();
    _tick?.cancel();
    _idle?.cancel();
    _refresh?.cancel();
    _deviceSync?.cancel();
    _climateSync?.cancel();
    _liveMatchSync?.cancel();
    _musicPoll?.cancel();
    _adguardPoll?.cancel();
    _bindWatchdog?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (event) {
        final inRestUi =
            _resting && !(_blackout && !_blackoutPeek);
        final frameoRest =
            inRestUi && _config.restMode != 'classic';
        final classicRest =
            inRestUi && _config.restMode == 'classic';
        // En veille : ne pas réveiller au premier contact (bulle musique / photos).
        // Sortie = tap fond (classic) ou tap photo (frameo).
        if (!inRestUi) {
          _wake();
        } else if (_blackout && !_blackoutPeek) {
          _wake();
        }
        _brightnessDrag = false;
        _brightnessDragAcc = 0;
        if (!_systemMenuOpen && event.position.dy <= 56) {
          _pullingFromTop = true;
        }
        if (frameoRest || classicRest) return;
        final now = DateTime.now();
        final last = _lastTapAt;
        if (last != null &&
            now.difference(last) < const Duration(milliseconds: 320) &&
            !_systemMenuOpen &&
            !_settingsOpen &&
            event.position.dy > 80) {
          unawaited(_toggleDndGesture());
          _lastTapAt = null;
        } else {
          _lastTapAt = now;
        }
      },
      onPointerMove: (event) {
        if (_systemMenuOpen || _settingsOpen) return;
        if (_pullingFromTop) {
          final dy = event.delta.dy;
          if (dy == 0) return;
          setState(() {
            _topPull = (_topPull + dy).clamp(0, 220);
          });
          return;
        }
        // En veille Frameo : le swipe sert aux photos, pas à la luminosité.
        if (_resting && _config.restMode != 'classic') return;
        // Glisser horizontal = luminosité (hors menu).
        final dx = event.delta.dx;
        final dy = event.delta.dy;
        if (!_brightnessDrag && dx.abs() > 8 && dx.abs() > dy.abs() * 1.4) {
          _brightnessDrag = true;
        }
        if (_brightnessDrag && dx != 0) {
          _brightnessDragAcc += dx;
          if (_brightnessDragAcc.abs() >= 18) {
            final steps = (_brightnessDragAcc / 18).truncate();
            _brightnessDragAcc -= steps * 18;
            unawaited(_nudgeBrightness(steps * 0.04));
          }
        }
      },
      onPointerUp: (_) {
        _brightnessDrag = false;
        _brightnessDragAcc = 0;
        _endTopPull();
      },
      onPointerCancel: (_) {
        _brightnessDrag = false;
        _brightnessDragAcc = 0;
        _endTopPull();
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 520),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: _resting
                ? RestScreen(
                    key: ValueKey(
                      _blackout && !_blackoutPeek
                          ? 'black'
                          : (_doNotDisturb ? 'night' : 'rest'),
                    ),
                    now: _now,
                    dimmed: _doNotDisturb,
                    blackout: _blackout && !_blackoutPeek,
                    weather: _weatherData,
                    roomTemp: _home.roomTemperature,
                    roomHumidity: _home.roomHumidity,
                    nextEvent: AgendaHelpers.nextEvent(_events, _now),
                    upcomingEvents: _upcomingAfterNext(_events, _now),
                    todayEvents: _todayEvents(_events, _now),
                    todayEventCount: _todayEvents(_events, _now).length,
                    todayMatch: _todayMatch,
                    nextMatch: _nextUpcomingMatch,
                    dayContext: _config.contextForDate(_now),
                    presencePlace: _config.presencePlace,
                    playback: _playback,
                    leaveAt: _morningBrief?.leaveAt ?? _cachedLeaveAt,
                    leaveHomeLabel: _config.homeLabel,
                    showClimate: _config.restShowClimate,
                    showWeather: _config.restShowWeather,
                    showNextEvent: _config.restShowNextEvent,
                    mode: _config.restMode,
                    slideSeconds: _config.frameoSlideSeconds,
                    shuffle: _config.frameoShuffle,
                    showClock: _config.frameoShowClock,
                    crossfadeMs: _config.frameoCrossfadeMs,
                    onExit: _wake,
                    onMusicPlayPause: () {
                      final wasPlaying = _playback?.playing == true;
                      _optimisticPlayback((p) => p.copyWith(playing: !wasPlaying));
                      unawaited(
                        _musicAction(
                          () => _music.playToggle(currentlyPlaying: wasPlaying),
                          blockUi: false,
                        ),
                      );
                    },
                    onMusicPrevious: () {
                      unawaited(
                        _musicAction(_music.previous, blockUi: false),
                      );
                    },
                    onMusicNext: () {
                      unawaited(
                        _musicAction(_music.next, blockUi: false),
                      );
                    },
                    onMusicStop: () {
                      _optimisticPlayback(
                        (p) => p.copyWith(playing: false, clearTrack: true),
                      );
                      unawaited(
                        _musicAction(_music.stop, blockUi: false),
                      );
                    },
                    onOpenMusic: _openMusicFromRest,
                  )
                : KeyedSubtree(
                    key: const ValueKey('dash'),
                    child: _dashboard(),
                  ),
          ),
          if (_topPull > 8 && !_systemMenuOpen)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Opacity(
                  opacity: (_topPull / 160).clamp(0.0, 1.0),
                  child: Container(
                    height: 48 + _topPull * 0.35,
                    alignment: Alignment.bottomCenter,
                    padding: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          const Color(0xFF151922).withValues(alpha: 0.95),
                          const Color(0xFF151922).withValues(alpha: 0),
                        ],
                      ),
                    ),
                    child: const Text(
                      'Menu système',
                      style: TextStyle(
                        color: SalonTheme.sand,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          // Zone tactile discrète en haut (aide le swipe même hors Listener)
          if (!_systemMenuOpen)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 40,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onVerticalDragUpdate: (details) {
                  _wake();
                  setState(() {
                    _pullingFromTop = true;
                    _topPull = (_topPull + details.delta.dy).clamp(0, 220);
                  });
                },
                onVerticalDragEnd: (_) => _endTopPull(),
              ),
            ),
          if (_systemMenuOpen)
            SystemControlSheet(
              doNotDisturb: _doNotDisturb,
              healthWifi: _health?.wifiLabel,
              healthAdmin: _health?.adminUrl,
              healthTime: _health?.timeLabel,
              brightness: _screenBrightness,
              backlightAvailable: _backlight.available,
              onBrightness: (v) {
                setState(() {
                  _brightnessManual = true;
                  _screenBrightness = v;
                });
                unawaited(_backlight.setRatio(v));
                _publishRuntime();
              },
              onClose: _closeSystemMenu,
              onPowerOff: () => unawaited(_powerOff()),
              onReboot: () => unawaited(_reboot()),
              onRestartApp: () => unawaited(_restartApp()),
              onRefresh: () {
                unawaited(_reload());
                unawaited(_syncDevices());
                _closeSystemMenu();
              },
              onOpenSettings: _requestSettingsUnlock,
              onShowBrief: () {
                setState(() => _systemMenuOpen = false);
                unawaited(_showMorningBrief(force: true));
              },
              onToggleDoNotDisturb: () async {
                setState(() {
                  _doNotDisturb = !_doNotDisturb;
                  // Repasse en auto si on coupe le mode nuit manuel.
                  if (!_doNotDisturb) _brightnessManual = false;
                });
                await _applyNightDim();
                _publishRuntime();
              },
            ),
          if (_settingsOpen)
            LocalSettingsSheet(
              controller: widget.controller,
              onClose: () => setState(() => _settingsOpen = false),
              onSaved: () {
                unawaited(_reload());
                setState(() {});
              },
            ),
          if (_briefShowing && _morningBrief != null)
            Positioned.fill(
              child: MorningBriefSheet(
                brief: _morningBrief!,
                homeLabel: _config.homeLabel,
                onClose: _closeMorningBrief,
                now: _now,
                weather: _weatherData,
                roomTemp: _home.roomTemperature,
                roomHumidity: _home.roomHumidity,
                todayEvents: _todayEvents(_events, _now),
                nextMatch: _todayMatch ?? _nextUpcomingMatch,
              ),
            ),
          if (_awaitingSettingsUnlock)
            Positioned.fill(
              child: Material(
                color: const Color(0xE010141C),
                child: SafeArea(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 36),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.phonelink_lock_rounded,
                            size: 56,
                            color: SalonTheme.sand.withValues(alpha: 0.9),
                          ),
                          const SizedBox(height: 22),
                          const Text(
                            'Confirmation sur le téléphone',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: SalonTheme.displayFont,
                              color: Colors.white,
                              fontSize: 26,
                              fontWeight: FontWeight.w300,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Accepte la demande dans l’app Salon Remote\npour ouvrir les réglages.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.65),
                              fontSize: 15,
                              height: 1.35,
                            ),
                          ),
                          const SizedBox(height: 28),
                          TextButton(
                            onPressed: _cancelSettingsUnlock,
                            child: const Text('Annuler'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          // Au-dessus de tout (dashboard + veille + blackout peek).
          if (_adguardAlertActive)
            AdGuardDownOverlay(
              kind: _adguardAlert,
              host: _adguardHealth?.hostSummary ?? _config.adguardHost,
              detail: _adguardHealth?.detail,
              onRetry: () => unawaited(_pollAdguard()),
              onEnableProtection: _adguardAlert == AdGuardAlertKind.protectionOff
                  ? _requestAdguardEnable
                  : null,
              awaitingRemoteApproval: _awaitingAdguardEnable,
            ),
        ],
      ),
    );
  }

  void _endTopPull() {
    if (_systemMenuOpen || _settingsOpen) return;
    if (_topPull >= 90) {
      _openSystemMenu();
      return;
    }
    if (_topPull != 0 || _pullingFromTop) {
      setState(() {
        _topPull = 0;
        _pullingFromTop = false;
      });
    }
  }

  String? _ageLabel(DateTime? at) {
    if (at == null) return null;
    final minutes = DateTime.now().difference(at).inMinutes;
    if (minutes < 4) return null;
    if (minutes < 60) return 'il y a $minutes min';
    final hours = minutes ~/ 60;
    return hours == 1 ? 'il y a 1 h' : 'il y a $hours h';
  }

  String _weatherPlaceName() {
    final lat = _config.latitude;
    final lon = _config.longitude;
    if ((lat - 46.6921).abs() < 0.05 && (lon - 6.7085).abs() < 0.05) {
      return 'Bercher';
    }
    return '${lat.toStringAsFixed(2)}, ${lon.toStringAsFixed(2)}';
  }

  AtmosphereMood get _atmosphereMood {
    if (_doNotDisturb || _home.activeScene == HomeScene.dodo) {
      return AtmosphereMood.night;
    }
    if (_home.activeScene == HomeScene.fete) return AtmosphereMood.party;
    return AtmosphereMood.day;
  }

  void _enterRest() {
    setState(() => _resting = true);
    _publishRuntime();
  }

  void _openSettings() => _requestSettingsUnlock();

  Widget _homeColumn() {
    return HomePanel(
      home: _home,
      doNotDisturb: _doNotDisturb,
      busyId: _busyDeviceId,
      errorMessage: _deviceError,
      presencePlace: _config.presencePlace,
      onDismissError: () => setState(() => _deviceError = null),
      onLeave: () => unawaited(_leaveHome()),
      onArrive: () => unawaited(_arriveHome()),
      onGradesTap: () {
        unawaited(
          showGradesPreview(
            context,
            loader: () => _grades.fetch(),
          ),
        );
      },
      onToggle: (id) async {
        setState(() {
          _busyDeviceId = id;
          _deviceError = null;
        });
        try {
          await _home.toggle(id);
          if (!mounted) return;
          setState(() {
            _busyDeviceId = null;
            _deviceError = null;
          });
          _publishRuntime();
        } catch (error) {
          if (!mounted) return;
          setState(() {
            _busyDeviceId = null;
            _deviceError =
                'Impossible pour le moment — ${error.toString().replaceFirst('Bad state: ', '')}';
          });
        }
      },
      onAdjustLight: (id) {
        final device = _home.devices.firstWhere((d) => d.id == id);
        unawaited(
          showLightAdjustDialog(
            context,
            device: device,
            initial: _home.lightState(id),
            onApply: ({
              required double hue,
              required double saturation,
              required double brightness,
            }) async {
              try {
                await _home.applyLight(
                  id,
                  hue: hue,
                  saturation: saturation,
                  brightness: brightness,
                );
                if (mounted) setState(() {});
              } catch (error) {
                if (mounted) {
                  setState(() {
                    _deviceError =
                        'Impossible pour le moment — ${error.toString().replaceFirst('Bad state: ', '')}';
                  });
                }
                rethrow;
              }
            },
            onResetWhite: () async {
              try {
                await _home.resetWhite(id);
                if (mounted) setState(() {});
              } catch (error) {
                if (mounted) {
                  setState(() {
                    _deviceError =
                        'Impossible pour le moment — ${error.toString().replaceFirst('Bad state: ', '')}';
                  });
                }
                rethrow;
              }
            },
          ),
        );
      },
      onAllOff: () async {
        setState(() {
          _busyDeviceId = 'all';
          _deviceError = null;
        });
        try {
          await _home.allOff();
          if (!mounted) return;
          setState(() => _busyDeviceId = null);
          _publishRuntime();
        } catch (error) {
          if (!mounted) return;
          setState(() {
            _busyDeviceId = null;
            _deviceError =
                'Impossible pour le moment — ${error.toString().replaceFirst('Bad state: ', '')}';
          });
        }
      },
      onDoNotDisturb: () async {
        setState(() => _doNotDisturb = !_doNotDisturb);
        await _applyNightDim();
        _publishRuntime();
      },
      onScene: (scene) async {
        setState(() {
          _busyDeviceId = 'scene';
          _deviceError = null;
        });
        try {
          final active = await _home.toggleScene(scene);
          await _applySceneExtras(scene, active);
          if (!mounted) return;
          setState(() => _busyDeviceId = null);
          _publishRuntime();
        } catch (error) {
          if (!mounted) return;
          setState(() {
            _busyDeviceId = null;
            _deviceError =
                'Scène: ${error.toString().replaceFirst('Bad state: ', '')}';
          });
        }
      },
    );
  }

  Widget _homeOverview() {
    final showWeather = _config.showWeather;
    final showCalendar = _config.showCalendar;
    final showClimate = _config.showClimate;
    final showHome = _config.showHome;
    final showMusic = _config.showMusic;

    return Column(
      children: [
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 300,
                child: ClockPanel(
                  now: _now,
                  showSeconds: _config.showClockSeconds,
                  showParty: _config.showParty,
                  showMatches: _config.showLsMatches,
                  party: _partyData,
                  partyError: _partyError,
                  onPartyTap: () {
                    showPartyDetailsDialog(
                      context,
                      party: _partyData,
                      error: _partyError,
                    );
                  },
                  matches: _matches,
                  matchError: _matchError,
                  aboveClock: showMusic
                      ? MusicBar(
                          playback: _playback,
                          busy: _musicBusy,
                          onStart: () =>
                              unawaited(_musicAction(_music.startMusic)),
                          onPlayPause: () => unawaited(
                            _musicAction(
                              () => _music.playToggle(
                                currentlyPlaying: _playback?.playing,
                              ),
                              blockUi: false,
                            ),
                          ),
                          onPrevious: () => unawaited(
                            _musicAction(_music.previous, blockUi: false),
                          ),
                          onNext: () => unawaited(
                            _musicAction(_music.next, blockUi: false),
                          ),
                          onStop: () => unawaited(
                            _musicAction(_music.stop, blockUi: false),
                          ),
                          onVolumeDown: () => unawaited(
                            _musicAction(
                              () => _music.volumeBy(
                                -10,
                                knownVolume: _playback?.volume,
                              ),
                              blockUi: false,
                            ),
                          ),
                          onVolumeUp: () => unawaited(
                            _musicAction(
                              () => _music.volumeBy(
                                10,
                                knownVolume: _playback?.volume,
                              ),
                              blockUi: false,
                            ),
                          ),
                        )
                      : null,
                ),
              ),
              if (showCalendar) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: CalendarPanel(
                    events: _events,
                    now: _now,
                    usingDemo: _usingDemoCalendar,
                    staleLabel: _ageLabel(_eventsFetchedAt),
                  ),
                ),
              ],
              if (showHome) ...[
                const SizedBox(width: 12),
                SizedBox(width: 280, child: _homeColumn()),
              ],
            ],
          ),
        ),
        if (showWeather || showClimate) ...[
          const SizedBox(height: 12),
          SizedBox(
            height: 140,
            child: Row(
              children: [
                if (showWeather)
                  Expanded(
                    flex: 5,
                    child: WeatherPanel(
                      weather: _weatherData,
                      placeName: _weatherPlaceName(),
                      staleLabel: _ageLabel(_weatherFetchedAt),
                    ),
                  ),
                if (showWeather && showClimate) const SizedBox(width: 12),
                if (showClimate)
                  Expanded(
                    flex: 4,
                    child: Builder(
                      builder: (context) {
                        final range = _home.climateHistory.dayMinMax();
                        return RoomClimatePanel(
                          temp: _home.roomTemperature,
                          humidity: _home.roomHumidity,
                          error: _home.roomTempError,
                          updatedAt: _home.roomTempUpdatedAt,
                          trend: _home.climateHistory.trend(),
                          sparkline: _home.climateHistory.sparkline(),
                          dayMin: range?.min,
                          dayMax: range?.max,
                          batteryState: _home.roomBatteryState,
                          batteryPercent: _home.roomBatteryPercent,
                          batteryAlert: _home.roomBatteryAlert,
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _pageBody() {
    return switch (_dashPage) {
      DashPage.home => _homeOverview(),
      DashPage.agenda => AgendaPage(
          events: _events,
          now: _now,
          usingDemo: _usingDemoCalendar,
          onRefresh: () => unawaited(_reload()),
        ),
      DashPage.notes => NotesPage(loader: () => _grades.fetch()),
      DashPage.weather => WeatherPage(
          config: _config,
          homeSeed: _weatherData,
          homePlaceName: _weatherPlaceName(),
        ),
      DashPage.climate => ClimatePage(
          temp: _home.roomTemperature,
          humidity: _home.roomHumidity,
          sparkline: _home.climateHistory.sparkline(
            points: 48,
            lookback: const Duration(days: 7),
          ),
          error: _home.roomTempError,
          dayMin: _home.climateHistory
              .statsFor(const Duration(days: 7))
              ?.min,
          dayMax: _home.climateHistory
              .statsFor(const Duration(days: 7))
              ?.max,
          weekAvg: _home.climateHistory
              .statsFor(const Duration(days: 7))
              ?.avg,
          trend: _home.climateHistory.trend(),
          updatedAt: _home.roomTempUpdatedAt,
          batteryState: _home.roomBatteryState,
          batteryPercent: _home.roomBatteryPercent,
          batteryAlert: _home.roomBatteryAlert,
          onRefresh: () async {
            await _syncClimate();
            if (mounted) setState(() {});
          },
        ),
      DashPage.music => MusicPage(
          playback: _playback,
          busy: _musicBusy,
          nestName: _config.nestDeviceName.trim().isEmpty
              ? 'Salon Benjamin'
              : _config.nestDeviceName.trim(),
          configured: _music.isConfigured,
          hasPlaylist: _config.spotifyPlaylistUri.trim().isNotEmpty,
          onPlayPause: () => unawaited(
            _musicAction(
              () => _music.playToggle(currentlyPlaying: _playback?.playing),
              blockUi: false,
            ),
          ),
          onPrevious: () =>
              unawaited(_musicAction(_music.previous, blockUi: false)),
          onNext: () => unawaited(_musicAction(_music.next, blockUi: false)),
          onStop: () => unawaited(_musicAction(_music.stop, blockUi: false)),
          onStart: () => unawaited(_musicAction(_music.startMusic)),
          onVolumeDown: () => unawaited(
            _musicAction(
              () => _music.volumeBy(-10, knownVolume: _playback?.volume),
              blockUi: false,
            ),
          ),
          onVolumeUp: () => unawaited(
            _musicAction(
              () => _music.volumeBy(10, knownVolume: _playback?.volume),
              blockUi: false,
            ),
          ),
          onVolumeChanged: (ratio) {
            if (_playback == null) return;
            setState(() {
              _playback = NestPlayback(
                playing: _playback!.playing,
                title: _playback!.title,
                artist: _playback!.artist,
                deviceName: _playback!.deviceName,
                error: _playback!.error,
                volume: ratio,
                albumArtUrl: _playback!.albumArtUrl,
                progressMs: _playback!.progressMs,
                durationMs: _playback!.durationMs,
                onNest: _playback!.onNest,
              );
            });
          },
          onVolumeCommit: (ratio) => unawaited(
            _musicAction(() => _music.setVolume(ratio), blockUi: false),
          ),
          loadPlaylists: () => _music.fetchPlaylists(),
          loadTracks: (pl) => _music.fetchPlaylistTracks(pl.id),
          onPlayPlaylist: (pl) => _musicAction(
            () async {
              if (pl.isLikedSongs) {
                await _music.playLikedSongs();
              } else {
                await _music.playPlaylist(pl.uri);
              }
            },
            message: 'Lecture « ${pl.name} »…',
            blockUi: false,
          ),
          onPlayTrack: (pl, track) => _musicAction(
            () async {
              if (pl.isLikedSongs) {
                await _music.playLikedSongs(trackUri: track.uri);
              } else {
                await _music.playPlaylist(pl.uri, trackUri: track.uri);
              }
            },
            message: 'Lecture « ${track.name} »…',
            blockUi: false,
          ),
          onDiagnose: () => unawaited(
            showMusicDiagnoseDialog(context, _music.diagnose),
          ),
        ),
      DashPage.lausanne => LausanneSportPage(seedMatches: _matches),
      DashPage.zigbee => const ZigbeeGatewayPage(),
    };
  }

  Widget _dashboard() {
    final showStrip = _config.showDayStrip && _dashPage == DashPage.home;
    final place =
        _config.homeLabel.trim().isEmpty ? 'Bercher' : _config.homeLabel;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: PhotoBackdrop(
        child: Atmosphere(
          mood: _atmosphereMood,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DashSideRail(
                  page: _dashPage,
                  onSelect: (p) => setState(() => _dashPage = p),
                  onRest: _enterRest,
                  onSettings: _openSettings,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    children: [
                      DashHeader(
                        place: place,
                        pageTitle: _dashPage == DashPage.home
                            ? place
                            : _dashPage.title,
                        onRest: _enterRest,
                        onSettings: _openSettings,
                      ),
                      const SizedBox(height: 12),
                      if (showStrip) ...[
                        SizedBox(
                          height: 64,
                          child: DayStrip(
                            weather: _weatherData,
                            leaveAt: _morningBrief?.leaveAt,
                            presencePlace: _config.presencePlace,
                            presenceMode: _config.presenceMode,
                            presenceUpdatedAt: _config.presenceUpdatedAt,
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      Expanded(child: _pageBody()),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
