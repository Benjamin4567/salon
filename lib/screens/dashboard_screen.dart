import 'dart:async';

import 'package:flutter/material.dart';

import '../models.dart';
import '../services/agenda_helpers.dart';
import '../services/backlight_service.dart';
import '../services/boot_warmup.dart';
import '../services/brief_store.dart';
import '../services/calendar_service.dart';
import '../services/config_controller.dart';
import '../services/espn_club_clock_service.dart';
import '../services/hockey_service.dart';
import '../services/ha_lan_devices.dart';
import '../services/home_service.dart';
import '../services/house_inventory.dart';
import '../services/ls_match_service.dart';
import '../services/service_monitor.dart';
import '../services/nala_feed_store.dart';
import '../services/nest_music_service.dart';
import '../services/ntfy_announce_service.dart';
import '../services/ntfy_inbox_service.dart';
import '../services/roomba_cache.dart';
import '../services/roomba_status.dart';
import '../services/runtime_controller.dart';
import '../services/salon_notify.dart';
import '../services/system_health.dart';
import '../services/super_league_service.dart';
import '../services/alpine_ski_service.dart';
import '../services/swiss_national_service.dart';
import '../services/system_service.dart';
import '../services/weather_service.dart';
import '../theme.dart';
import '../widgets/announce_page.dart';
import '../widgets/calendar_panel.dart';
import '../widgets/chrome.dart';
import '../widgets/dashboard_chrome.dart';
import '../widgets/agenda_month_page.dart';
import '../widgets/alpine_ski_overlay.dart';
import '../widgets/dash_pages.dart';
import '../widgets/doorbell_overlay.dart';
import '../widgets/live_match_ticker.dart';
import '../widgets/event_detail_sheet.dart';
import '../widgets/goal_overlay.dart';
import '../widgets/home_panel.dart';
import '../widgets/house_control_sheet.dart';
import '../widgets/match_event_overlay.dart';
import '../widgets/lyrics_fullscreen.dart';
import '../widgets/music_bar.dart';
import '../widgets/music_page.dart';
import '../widgets/nala_page.dart';
import '../widgets/notify_overlay.dart';
import '../widgets/photo_backdrop.dart';
import '../widgets/roomba_strip.dart';
import '../widgets/services_page.dart';
import '../widgets/sports_panels.dart';
import '../widgets/system_control_sheet.dart';
import '../widgets/weather_panel.dart';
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
  final _backlight = BacklightService();
  final _system = SystemService();
  final _lsService = LsMatchService();
  final _hockeyService = HockeyService();
  final _sslService = SuperLeagueService();
  final _espnClock = EspnClubClockService();
  final _swissNational = SwissNationalService();
  final _skiService = AlpineSkiService();
  late NestMusicService _music;
  late NtfyAnnounceService _ntfy;
  late NtfyInboxService _ntfyInbox;

  late HomeService _home;
  late DateTime _now;
  Timer? _tick;
  Timer? _idle;
  Timer? _refresh;
  Timer? _deviceSync;
  Timer? _serviceProbe;
  Timer? _climateSync;
  Timer? _musicPoll;
  bool _serviceProbeBusy = false;
  final ServiceMonitor _services = ServiceMonitor.instance;
  final HaLanDevicesService _haLan = HaLanDevicesService();
  HaPrinterStatus? _haPrinter;
  HaRouterStatus? _haRouter;
  /// Services déjà alertés ntfy tant qu’ils restent DOWN (évite le spam).
  final Set<String> _serviceDownAlerted = {};
  Timer? _bindWatchdog;
  Timer? _sportsRefresh;
  Timer? _liveScorePoll;
  Timer? _liveTickerPoll;
  Timer? _configDebounce;

  List<LsMatch> _lsMatches = const [];
  String? _lsError;
  List<HockeyMatch> _hockeyMatches = const [];
  String? _hockeyError;
  List<NlStandingRow> _nlStandings = const [];
  String? _nlError;
  List<NlStandingRow> _sslStandings = const [];
  String? _sslError;
  SwissNationalLiveMatch? _swissLive;
  /// Démo portail Nati/Suisse — ignore le fetch live tant que forcé.
  bool _swissLiveForced = false;
  List<AlpineSkiRace> _skiRaces = const [];
  String? _skiError;
  bool _skiLiveForced = false;
  AlpineSkiRace? _skiOverlay;
  bool _skiOverlayDemo = false;
  DateTime? _sportsFetchedAt;
  bool _sportsLoading = false;

  /// Score « pour » LS / Fribourg (null = pas encore initialisé).
  int? _prevLsOwnScore;
  int? _prevFriOwnScore;
  String? _trackedLsMatchId;
  String? _trackedFriMatchId;

  GoalTeam? _goalTeam;
  String _goalScoreLabel = '';
  String? _goalSubtitle;
  String? _goalScorer;
  String? _goalTeamName;
  String? _goalLogoUrl;
  int _goalAnimKey = 0;

  /// Cartons / changements déjà vus (évite replay au boot).
  final Set<String> _seenLsCardIds = {};
  final Set<String> _seenLsSubIds = {};
  bool _lsEventsSeeded = false;
  LsMatchPhase? _lsTrackedPhase;
  final List<_QueuedMatchEvent> _matchEventQueue = [];
  _QueuedMatchEvent? _activeMatchEvent;
  int _matchEventAnimKey = 0;

  SalonNotification? _activeNotify;
  SalonNotification? _lastNotify;
  final List<SalonNotification> _notifyQueue = [];
  int _notifyAnimKey = 0;
  RoombaStatus? _roomba;

  WeatherSnapshot? _weatherData;
  DateTime? _weatherFetchedAt;
  DateTime? _eventsFetchedAt;
  List<CalendarEvent> _events = const [];
  List<String> _calendarErrors = const [];
  bool _resting = false;
  bool _lyricsFullscreen = false;
  bool _doNotDisturb = false;
  bool _blackout = false;
  bool _blackoutPeek = false; // réveil tactile temporaire pendant blackout
  Timer? _blackoutPeekTimer;
  /// Extinction manuelle (bouton menu) — réveil tactile → programme habituel.
  bool _manualScreenOff = false;

  bool get _displayOff =>
      _manualScreenOff || (_blackout && !_blackoutPeek);
  bool _usingDemoCalendar = true;
  String? _busyDeviceId;
  String? _deviceError;
  bool _systemMenuOpen = false;
  DashPage _dashPage = DashPage.home;
  /// Pages déjà ouvertes — reste en mémoire pour éviter le saccadé au rail.
  final Set<DashPage> _visitedPages = {DashPage.home};
  bool _doorbellOverlay = false;
  LiveTickerKind? _liveTickerKind;
  String? _liveTickerLsId;
  String? _liveTickerHockeyId;
  bool _liveTickerDemo = false;
  List<HockeyTickerEvent> _liveTickerHockeyEvents = const [];
  bool _liveTickerLoading = false;
  String? _liveTickerError;
  LsMatch? _liveTickerDemoLs;
  HockeyMatch? _liveTickerDemoHockey;

  bool get _liveTickerOpen => _liveTickerKind != null;
  bool get _skiOverlayOpen => _skiOverlay != null;
  List<AlpineSkiRace> get _skiLiveRaces =>
      _skiRaces.where((r) => r.isLive && !r.isCancelled).toList();
  MorningBrief? _morningBrief;
  String? _cachedLeaveAt;
  double _topPull = 0;
  bool _pullingFromTop = false;
  SystemHealth? _health;
  NestPlayback? _playback;
  bool _musicBusy = false;
  /// Volume choisi par l’UI — le poll Spotify ne doit pas l’écraser.
  double? _volumeOverride;
  double _screenBrightness = 1.0;
  AppConfig get _config => widget.controller.config;

  @override
  void initState() {
    super.initState();
    _home = HomeService(_config);
    _music = NestMusicService(
      _config,
      onRememberNestId: (id, {String? name}) async {
        // Ne jamais écraser le nom Nest configuré (Salon) avec une autre
        // enceinte (ex. chambre) — on mémorise seulement l’id Connect.
        if (_config.spotifyNestDeviceId == id) return;
        await widget.controller.replace(
          _config.copyWith(spotifyNestDeviceId: id),
        );
      },
    );
    _ntfy = NtfyAnnounceService(_config);
    _ntfyInbox = NtfyInboxService(onMessage: _enqueueNotify);
    _ntfyInbox.updateConfig(_config);
    _now = DateTime.now();
    final seed = widget.seed;
    if (seed != null) {
      _weatherData = seed.weather;
      _events = seed.events;
      _calendarErrors = seed.calendarErrors;
      _usingDemoCalendar = seed.usingDemoCalendar;
      _playback = seed.playback;
      if (seed.lsMatches.isNotEmpty) _lsMatches = seed.lsMatches;
      if (seed.hockeyMatches.isNotEmpty) _hockeyMatches = seed.hockeyMatches;
      if (seed.nlStandings.isNotEmpty) _nlStandings = seed.nlStandings;
      if (seed.sslStandings.isNotEmpty) _sslStandings = seed.sslStandings;
      if (seed.lsMatches.isNotEmpty ||
          seed.hockeyMatches.isNotEmpty ||
          seed.nlStandings.isNotEmpty ||
          seed.sslStandings.isNotEmpty) {
        _sportsFetchedAt = DateTime.now();
      }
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
    _services.updateConfig(_config);
    _services.addListener(_onServicesChanged);
    _bindRuntime();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      // Pas de setState ici : rebuild complet = clinotement (BackdropFilter / fond).
      // L’horloge et les countdowns tickent localement dans leurs widgets.
      _now = DateTime.now();
      // Blackout seulement — plus de dim nuit (évite le clinotement backlight).
      unawaited(_applyBlackout());
      unawaited(_tickNalaReminders());
      _publishRuntime();
    });
    _armIdle();
    unawaited(_boot());
    _restartPeriodicTimers();
    _sportsRefresh = Timer.periodic(
      const Duration(minutes: 20),
      (_) => unawaited(_reloadSports(force: true)),
    );
    // Live foot/hockey : refresh score + chrono toutes les 5 s.
    _liveScorePoll = Timer.periodic(
      const Duration(seconds: 5),
      (_) => unawaited(_pollLiveScores()),
    );
    // Seed déjà chargé pendant le splash — pas de re-fetch immédiat.
    unawaited(_prefetchBriefLeave());
    unawaited(_pollLiveScores());
    unawaited(_loadRoombaCache());
    _bindWatchdog = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted) return;
      if (!widget.runtime.bound) {
        _bindRuntime();
      }
    });
  }

  Future<void> _loadRoombaCache() async {
    final cached = await RoombaCache.load();
    if (!mounted || cached == null || !cached.hasData) return;
    if (_roomba != null && _roomba!.hasData) return;
    setState(() => _roomba = cached);
  }

  void _onServicesChanged() {
    if (!mounted) return;
    setState(() {});
    _publishRuntime();
    _checkServiceDownAlerts();
  }

  void _checkServiceDownAlerts() {
    for (final s in _services.statuses) {
      if (!s.effectiveUp) {
        if (_serviceDownAlerted.add(s.id)) {
          unawaited(_notifyServiceDown(s));
        }
      } else {
        _serviceDownAlerted.remove(s.id);
      }
    }
  }

  Future<void> _notifyServiceDown(ServiceProbeResult s) async {
    if (!_config.ntfyConfigured) return;
    final host = Uri.tryParse(s.url)?.host ?? s.url;
    final detail = (s.error ?? 'injoignable').trim();
    final sim = s.simulatedDown ? ' (test)' : '';
    try {
      await _ntfy.send(
        title: '${s.name} indisponible$sim',
        body: detail.isEmpty
            ? 'Le service $host ne répond plus.'
            : '$host — $detail',
        key: 'svc-down-${s.id}',
        tags: 'warning',
      );
    } catch (e) {
      debugPrint('ntfy service down: $e');
    }
  }

  void _restartPeriodicTimers() {
    _deviceSync?.cancel();
    _serviceProbe?.cancel();
    _climateSync?.cancel();
    _musicPoll?.cancel();
    _refresh?.cancel();
    // Toutes les lampes (mural + Maison) : ON/OFF toutes les 10 s, même en veille.
    _deviceSync = Timer.periodic(
      const Duration(seconds: 10),
      (_) => unawaited(_syncDevices(includeClimate: false)),
    );
    final probeSecs = _config.serviceProbeSeconds.clamp(5, 300);
    _serviceProbe = Timer.periodic(
      Duration(seconds: probeSecs),
      (_) => unawaited(_probeServices()),
    );
    // Capteur salon : indépendant des lampes et du blackout.
    _climateSync = Timer.periodic(
      Duration(minutes: _config.climateRefreshMinutes.clamp(1, 60)),
      (_) => unawaited(_syncClimate()),
    );
    // Paroles : 3 s mini (1 s provoquait des 429 Spotify).
    final musicSecs = _lyricsFullscreen
        ? _config.musicPollSeconds.clamp(3, 60)
        : _config.musicPollSeconds.clamp(3, 60);
    _musicPoll = Timer.periodic(
      Duration(seconds: musicSecs),
      (_) {
        unawaited(_pollMusic());
      },
    );
    _refresh = Timer.periodic(
      Duration(minutes: _config.dataRefreshMinutes.clamp(1, 60)),
      (_) {
        unawaited(_reload());
        unawaited(_refreshBriefCache());
      },
    );
  }

  void _bindRuntime() {
    widget.runtime.bind(
      owner: this,
      setBrightness: (ratio) async {
        if (!mounted) {
          throw StateError('Tableau en cours de rechargement');
        }
        // Ignore les demandes de dim — toujours 100 % hors blackout.
        setState(() {
          _screenBrightness = 1.0;
          _resting = false;
        });
        await _applyFullBrightness();
        _armIdle();
        _publishRuntime();
      },
      setResting: (on) async {
        if (!mounted) {
          throw StateError('Tableau en cours de rechargement');
        }
        if (on) {
          _goToRest();
        } else {
          _dismissOverlays();
          setState(() {
            _resting = false;
            _dashPage = DashPage.home;
          });
          _armIdle();
          _publishRuntime();
        }
      },
      setDnd: (on) async {
        // DND désactivé — luminosité toujours 100 % (hors blackout).
        if (!mounted) {
          throw StateError('Tableau en cours de rechargement');
        }
        if (_doNotDisturb) {
          setState(() => _doNotDisturb = false);
        }
        await _applyFullBrightness();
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
      triggerGoal: (team) async {
        if (!mounted) {
          throw StateError('Tableau en cours de rechargement');
        }
        final t = team.trim().toLowerCase();
        final goalTeam =
            (t == 'fribourg' || t == 'fri') ? GoalTeam.fribourg : GoalTeam.ls;
        _fireGoalCelebration(
          team: goalTeam,
          scoreLabel: '1 – 0',
          subtitle: 'Test portail',
          scorerName: goalTeam == GoalTeam.ls
              ? 'Florent MOLLET'
              : 'Christoph BERTSCHY',
          teamName: goalTeam == GoalTeam.ls
              ? 'FC Lausanne-Sport'
              : 'Fribourg-Gottéron',
          logoUrl: goalTeam == GoalTeam.ls
              ? ''
              : HockeyService.logoUrlFor(
                  name: 'Fribourg-Gottéron',
                  shortName: 'FRI',
                ),
        );
      },
      triggerNotify: ({
        required String title,
        String body = '',
        String? icon,
        int? priority,
        int? seconds,
      }) async {
        if (!mounted) {
          throw StateError('Tableau en cours de rechargement');
        }
        _enqueueNotify(
          SalonNotification.create(
            title: title,
            body: body,
            iconKey: icon,
            priority: priority ?? 3,
            displaySeconds: seconds ?? 10,
          ),
        );
      },
      updateRoombaStatus: (json) async {
        if (!mounted) {
          throw StateError('Tableau en cours de rechargement');
        }
        final next = RoombaStatus.fromJson(json);
        setState(() => _roomba = next);
        unawaited(RoombaCache.save(next));
      },
      triggerSkiLive: (mode) async {
        if (!mounted) {
          throw StateError('Tableau en cours de rechargement');
        }
        final m = mode.trim().toLowerCase();
        if (m == 'clear') {
          setState(() {
            _skiLiveForced = false;
            _skiOverlay = null;
            _skiOverlayDemo = false;
          });
          unawaited(_refreshSki(force: true));
          return;
        }
        final live = _skiLiveRaces;
        setState(() {
          _skiLiveForced = live.isEmpty;
          if (live.isEmpty) {
            _skiRaces = [AlpineSkiRace.demoLive()];
          }
        });
        _goToRest();
      },
      triggerSwissLive: (sport) async {
        if (!mounted) {
          throw StateError('Tableau en cours de rechargement');
        }
        final s = sport.trim().toLowerCase();
        if (s == 'clear') {
          setState(() {
            _swissLiveForced = false;
            _swissLive = null;
          });
          unawaited(_pollLiveScores());
          return;
        }
        final demo = s == 'hockey'
            ? SwissNationalLiveMatch.demoHockey()
            : SwissNationalLiveMatch.demoFootball();
        setState(() {
          _swissLiveForced = true;
          _swissLive = demo;
        });
        _goToRest();
      },
      triggerNalaFeed: (slot) async {
        if (!mounted) {
          throw StateError('Tableau en cours de rechargement');
        }
        await _showNalaFeedReminder(slot, force: true);
      },
      triggerDoorbell: () async {
        if (!mounted) {
          throw StateError('Tableau en cours de rechargement');
        }
        _showDoorbellOverlay();
      },
      triggerLiveTicker: (team) async {
        if (!mounted) {
          throw StateError('Tableau en cours de rechargement');
        }
        _showLiveTickerFromPortal(team);
      },
      triggerMatchEvent: (kind) async {
        if (!mounted) {
          throw StateError('Tableau en cours de rechargement');
        }
        final k = kind.trim().toLowerCase();
        if (k == 'red') {
          _enqueueMatchEvent(
            _QueuedMatchEvent(
              kind: MatchEventKind.redCard,
              playerPrimary: 'N. Beloko',
              teamName: 'FC Lausanne-Sport',
              minute: '88',
              detail: 'Test portail',
            ),
          );
        } else if (k == 'sub') {
          _enqueueMatchEvent(
            _QueuedMatchEvent(
              kind: MatchEventKind.substitution,
              playerPrimary: 'B. Lekoueiry',
              playerSecondary: 'F. Mollet',
              teamName: 'FC Lausanne-Sport',
              minute: '46',
              detail: 'Test portail',
            ),
          );
        } else if (k == 'kickoff' || k == 'debut' || k == 'start') {
          _enqueueMatchEvent(
            _QueuedMatchEvent(
              kind: MatchEventKind.kickoff,
              playerPrimary: 'Sion',
              teamName: 'Coupe Suisse',
              detail: 'Test portail',
              scoreLabel: '0 – 0',
              homeLabel: 'FC Lausanne-Sport',
              awayLabel: 'FC Sion',
            ),
          );
        } else if (k == 'ht' || k == 'halftime' || k == 'mitemps') {
          _enqueueMatchEvent(
            _QueuedMatchEvent(
              kind: MatchEventKind.halfTime,
              playerPrimary: 'Sion',
              teamName: 'Coupe Suisse',
              detail: 'Test portail',
              scoreLabel: '2 – 0',
              homeLabel: 'FC Lausanne-Sport',
              awayLabel: 'FC Sion',
            ),
          );
        } else if (k == '2nd' || k == 'secondhalf' || k == 'reprise') {
          _enqueueMatchEvent(
            _QueuedMatchEvent(
              kind: MatchEventKind.secondHalf,
              playerPrimary: 'Sion',
              teamName: 'Coupe Suisse',
              detail: 'Test portail',
              scoreLabel: '2 – 0',
              homeLabel: 'FC Lausanne-Sport',
              awayLabel: 'FC Sion',
            ),
          );
        } else if (k == 'ft' || k == 'fulltime' || k == 'fin') {
          _enqueueMatchEvent(
            _QueuedMatchEvent(
              kind: MatchEventKind.fullTime,
              playerPrimary: 'Sion',
              teamName: 'Coupe Suisse',
              detail: 'Test portail',
              scoreLabel: '5 – 1',
              homeLabel: 'FC Lausanne-Sport',
              awayLabel: 'FC Sion',
            ),
          );
        } else {
          _enqueueMatchEvent(
            _QueuedMatchEvent(
              kind: MatchEventKind.yellowCard,
              playerPrimary: 'O. Custodio',
              teamName: 'FC Lausanne-Sport',
              minute: '34',
              detail: 'Test portail',
            ),
          );
        }
      },
    );
    _publishRuntime();
  }

  void _fireGoalCelebration({
    required GoalTeam team,
    required String scoreLabel,
    String? subtitle,
    String? scorerName,
    String? teamName,
    String? logoUrl,
  }) {
    setState(() {
      _goalTeam = team;
      _goalScoreLabel = scoreLabel;
      _goalSubtitle = subtitle;
      _goalScorer = scorerName;
      _goalTeamName = teamName;
      _goalLogoUrl = logoUrl;
      _goalAnimKey++;
    });
  }

  void _clearGoalCelebration() {
    if (!mounted) return;
    if (_goalTeam == null) return;
    setState(() {
      _goalTeam = null;
      _goalSubtitle = null;
      _goalScorer = null;
      _goalTeamName = null;
      _goalLogoUrl = null;
    });
    _pumpMatchEventQueue();
    _pumpNotifyQueue();
  }

  void _enqueueMatchEvent(_QueuedMatchEvent event) {
    _matchEventQueue.add(event);
    _pumpMatchEventQueue();
  }

  void _pumpMatchEventQueue() {
    if (!mounted) return;
    if (_activeMatchEvent != null || _goalTeam != null) return;
    if (_matchEventQueue.isEmpty) return;
    setState(() {
      _activeMatchEvent = _matchEventQueue.removeAt(0);
      _matchEventAnimKey++;
    });
  }

  void _clearMatchEvent() {
    if (!mounted) return;
    if (_activeMatchEvent == null) return;
    setState(() => _activeMatchEvent = null);
    _pumpMatchEventQueue();
    _pumpNotifyQueue();
  }

  void _enqueueNotify(SalonNotification notification) {
    if (!mounted) return;
    // Déduplique le même id / titre récent.
    final dup = _activeNotify?.id == notification.id ||
        _notifyQueue.any((n) => n.id == notification.id);
    if (dup) return;
    setState(() => _lastNotify = notification);
    _notifyQueue.add(notification);
    _pumpNotifyQueue();
  }

  int _nalaReminderMinute = -1;

  Future<void> _tickNalaReminders() async {
    final n = DateTime.now();
    final minuteKey = n.hour * 60 + n.minute;
    if (minuteKey == _nalaReminderMinute) return;
    // Une fois par minute calendaire.
    if (n.second > 5) return;
    _nalaReminderMinute = minuteKey;
    if (n.hour == 8 && n.minute == 0) {
      await _showNalaFeedReminder('morning');
    } else if (n.hour == 18 && n.minute == 0) {
      await _showNalaFeedReminder('evening');
    }
  }

  Future<void> _showNalaFeedReminder(
    String slot, {
    bool force = false,
  }) async {
    if (!mounted) return;
    final s = slot.trim().toLowerCase();
    final morning = s == 'morning' || s == 'matin' || s == '8h';
    final evening = s == 'evening' || s == 'soir' || s == '18h';
    if (!morning && !evening) return;

    final key = morning ? 'morning' : 'evening';
    if (!force && await NalaFeedStore.wasReminderFired(key)) return;

    final water = NalaFeedStore.isWaterDay();
    final SalonNotification notif;
    if (morning) {
      final body = water
          ? 'Eau · croquettes · 75g de pâtée\nTouche Fait pour cocher les 3 cases.'
          : 'Croquettes · 75g de pâtée\nTouche Fait pour cocher les cases du matin.';
      notif = SalonNotification.create(
        id: 'nala-morning-${NalaFeedStore.dayKey()}',
        title: 'Repas de Nala — 8h',
        body: body,
        iconKey: 'nala',
        priority: 4,
        sticky: true,
        actionId: 'nala_morning',
        actionLabel: 'Fait',
      );
    } else {
      notif = SalonNotification.create(
        id: 'nala-evening-${NalaFeedStore.dayKey()}',
        title: 'Repas de Nala — 18h',
        body: '75g de pâtée\nTouche Fait pour cocher la case du soir.',
        iconKey: 'nala',
        priority: 4,
        sticky: true,
        actionId: 'nala_evening',
        actionLabel: 'Fait',
      );
    }

    if (!force) {
      await NalaFeedStore.markReminderFired(key);
    }
    if (!_resting) {
      _goToRest();
    }
    _enqueueNotify(notif);
  }

  Future<void> _onNotifyAction(String actionId) async {
    final id = actionId.trim().toLowerCase();
    if (id == 'nala_morning') {
      await NalaFeedStore.markMorningDone();
    } else if (id == 'nala_evening') {
      await NalaFeedStore.markEveningDone();
    }
  }

  void _pumpNotifyQueue() {
    if (!mounted) return;
    if (_activeNotify != null || _goalTeam != null) return;
    if (_notifyQueue.isEmpty) return;
    final next = _notifyQueue.removeAt(0);
    setState(() {
      _activeNotify = next;
      _lastNotify = next;
      _notifyAnimKey++;
    });
    // Blackout : révèle brièvement l’écran pour lire la notif.
    if (_blackout && !_blackoutPeek) {
      _peekFromBlackout();
    }
  }

  void _clearNotify() {
    if (!mounted) return;
    if (_activeNotify == null) return;
    setState(() => _activeNotify = null);
    _pumpNotifyQueue();
  }

  void _detectLsMatchEvents(LsMatch? ls) {
    if (ls == null) return;
    if (!_lsEventsSeeded) {
      // Seed sans animer (boot / nouveau match).
      _seenLsCardIds
        ..clear()
        ..addAll(ls.cardEvents.map((e) => e.id));
      _seenLsSubIds
        ..clear()
        ..addAll(ls.substitutionEvents.map((e) => e.id));
      _lsTrackedPhase = ls.phase;
      _lsEventsSeeded = true;
      return;
    }

    _detectLsPhaseTransitions(ls);

    // Match déjà filtré par _liveOrTodayLs — toujours annoncer les nouveaux
    // événements (ne plus bloquer sur isLive flaky de l’API).
    for (final c in ls.cardEvents) {
      if (c.isCancelled || _seenLsCardIds.contains(c.id)) continue;
      _seenLsCardIds.add(c.id);
      _enqueueMatchEvent(
        _QueuedMatchEvent(
          kind: c.isRed ? MatchEventKind.redCard : MatchEventKind.yellowCard,
          playerPrimary: c.playerName,
          teamName: c.teamName,
          minute: c.minute,
          detail: c.kindLabel,
        ),
      );
    }
    for (final s in ls.substitutionEvents) {
      if (_seenLsSubIds.contains(s.id)) continue;
      _seenLsSubIds.add(s.id);
      _enqueueMatchEvent(
        _QueuedMatchEvent(
          kind: MatchEventKind.substitution,
          playerPrimary: s.playerOn,
          playerSecondary: s.playerOff,
          teamName: s.teamName,
          minute: s.minute,
          detail: s.reason.isEmpty ? null : s.reason,
        ),
      );
    }
  }

  void _detectLsPhaseTransitions(LsMatch ls) {
    final next = ls.phase;
    final prev = _lsTrackedPhase;
    if (prev == null) {
      _lsTrackedPhase = next;
      return;
    }
    if (next == prev) return;
    // Ignore les retours arrière (glitch API).
    if (next.index < prev.index) {
      _lsTrackedPhase = next;
      return;
    }
    _lsTrackedPhase = next;

    // Enfile chaque phase franchie (poll lent → plusieurs d’un coup).
    for (var i = prev.index + 1; i <= next.index; i++) {
      final crossed = LsMatchPhase.values[i];
      final kind = switch (crossed) {
        LsMatchPhase.firstHalf => MatchEventKind.kickoff,
        LsMatchPhase.halfTime => MatchEventKind.halfTime,
        LsMatchPhase.secondHalf => MatchEventKind.secondHalf,
        LsMatchPhase.finished => MatchEventKind.fullTime,
        LsMatchPhase.pre => null,
      };
      if (kind == null) continue;
      final detail = switch (kind) {
        MatchEventKind.kickoff => 'Début du match',
        MatchEventKind.halfTime => 'Fin de la 1ʳᵉ période',
        MatchEventKind.secondHalf => 'Début de la 2ᵉ période',
        MatchEventKind.fullTime =>
          ls.competition.isEmpty ? 'Match terminé' : ls.competition,
        _ => null,
      };
      _enqueueMatchEvent(
        _QueuedMatchEvent(
          kind: kind,
          playerPrimary: ls.shortOpponent,
          teamName: ls.competition.isEmpty ? null : ls.competition,
          detail: detail,
          scoreLabel: ls.hasScore
              ? ls.scoreLabel
              : (kind == MatchEventKind.kickoff ? '0 – 0' : null),
          // Noms complets → logos assets / CDN (pas les short « LS »).
          homeLabel: ls.homeTeam,
          awayLabel: ls.awayTeam,
          homeLogoUrl: ls.homeLogoUrl,
          awayLogoUrl: ls.awayLogoUrl,
        ),
      );
    }
  }

  int? _ownScoreLs(LsMatch m) => m.isHome ? m.homeScore : m.awayScore;
  int? _ownScoreFri(HockeyMatch m) => m.isHome ? m.homeScore : m.awayScore;

  LsMatch? _liveOrTodayLs(List<LsMatch> list) {
    for (final m in list) {
      if (m.isLive) return m;
    }
    for (final m in list) {
      if (m.isToday) return m;
    }
    return null;
  }

  HockeyMatch? _liveOrTodayFri(List<HockeyMatch> list) {
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day);
    for (final m in list) {
      if (m.isLive) return m;
    }
    for (final m in list) {
      final d = DateTime(m.date.year, m.date.month, m.date.day);
      if (d == day) return m;
    }
    return null;
  }

  void _detectGoals({
    required List<LsMatch> lsMatches,
    required List<HockeyMatch> hockeyMatches,
  }) {
    final ls = _liveOrTodayLs(lsMatches);
    if (ls != null) {
      final id = ls.id ?? '${ls.date.toIso8601String()}-${ls.opponent}';
      final own = _ownScoreLs(ls);
      if (_trackedLsMatchId != id) {
        _trackedLsMatchId = id;
        _prevLsOwnScore = own;
        _lsEventsSeeded = false; // re-seed cartons/subs/phases du nouveau match
        _lsTrackedPhase = null;
      } else if (own != null &&
          _prevLsOwnScore != null &&
          own > _prevLsOwnScore! &&
          (ls.isLive || ls.isToday)) {
        // isToday : l’API LS marque souvent mal le live (Coupe, etc.).
        _prevLsOwnScore = own;
        _fireGoalCelebration(
          team: GoalTeam.ls,
          scoreLabel: ls.scoreLabel,
          subtitle: 'vs ${ls.shortOpponent}',
          scorerName: ls.lastOwnScorer,
          teamName: LsMatch.lsName,
          logoUrl: ls.isHome ? ls.homeLogoUrl : ls.awayLogoUrl,
        );
      } else if (own != null) {
        _prevLsOwnScore = own;
      }
      _detectLsMatchEvents(ls);
    }

    final fri = _liveOrTodayFri(hockeyMatches);
    if (fri != null) {
      final id = fri.id ??
          '${fri.date.toIso8601String()}-${fri.opponentName}';
      final own = _ownScoreFri(fri);
      if (_trackedFriMatchId != id) {
        _trackedFriMatchId = id;
        _prevFriOwnScore = own;
      } else if (own != null &&
          _prevFriOwnScore != null &&
          own > _prevFriOwnScore! &&
          (fri.isLive || fri.isToday)) {
        // isToday : même garde-fou que LS (statut API parfois flou).
        _prevFriOwnScore = own;
        _fireGoalCelebration(
          team: GoalTeam.fribourg,
          scoreLabel: fri.scoreLabel,
          subtitle:
              'vs ${fri.opponentName.replaceFirst(RegExp(r'\s*\([A-Z]{3}\)$'), '')}',
          teamName: fri.isHome ? fri.homeName : fri.awayName,
          logoUrl: fri.isHome ? fri.homeLogoUrl : fri.awayLogoUrl,
        );
      } else if (own != null) {
        _prevFriOwnScore = own;
      }
    }
  }

  Future<void> _pollLiveScores() async {
    if (_blackout && !_blackoutPeek) return;
    try {
      final results = await Future.wait([
        _lsService.fetchTodayMatch(),
        _hockeyService.fetchFribourgGames(),
        _swissNational.fetchLive(),
      ]);
      if (!mounted) return;
      final todayLs = results[0] as LsMatch?;
      final games = results[1] as List<HockeyMatch>;
      final swiss = results[2] as SwissNationalLiveMatch?;
      List<AlpineSkiRace>? ski;
      try {
        ski = await _skiService.fetchLiveSnapshot();
      } catch (e) {
        debugPrint('Ski live: $e');
      }

      var lsToday = todayLs;
      if (lsToday != null && lsToday.isLive) {
        try {
          lsToday = await _espnClock.enrichLs(lsToday);
        } catch (_) {}
      }
      var lsList = _lsMatches;
      if (lsToday != null) {
        final id = lsToday.id;
        final idx = lsList.indexWhere(
          (m) =>
              (id != null && m.id == id) ||
              (m.date.year == lsToday!.date.year &&
                  m.date.month == lsToday.date.month &&
                  m.date.day == lsToday.date.day &&
                  m.opponent == lsToday.opponent),
        );
        if (idx >= 0) {
          final copy = List<LsMatch>.from(lsList);
          copy[idx] = lsToday;
          lsList = copy;
        } else {
          lsList = [lsToday, ...lsList];
        }
      }

      // fetchFribourgGames renvoie déjà recent+live+upcoming (NL+CHL).
      final hkList = games.isNotEmpty ? games : _hockeyMatches;

      _detectGoals(lsMatches: lsList, hockeyMatches: hkList);
      if (!mounted) return;
      setState(() {
        _lsMatches = lsList;
        _hockeyMatches = hkList;
        if (!_swissLiveForced) {
          _swissLive = swiss;
        }
        if (!_skiLiveForced && ski != null) {
          _skiRaces = ski;
          _skiError = null;
        }
        if (_skiOverlay != null && !_skiOverlayDemo) {
          final id = _skiOverlay!.raceId;
          for (final r in _skiRaces) {
            if (r.raceId == id) {
              _skiOverlay = r;
              break;
            }
          }
        }
      });
    } catch (e) {
      debugPrint('Live scores: $e');
    }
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
      blackout: _displayOff,
      presencePlace: _config.presencePlace,
      presenceUpdatedAt: _config.presenceUpdatedAt,
      presenceMode: _config.presenceMode,
      playback: _playback,
      musicBusy: _musicBusy,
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
      services: _services.statuses.map((s) => s.toJson()).toList(),
      servicesHasDown: _services.hasDown,
      servicesSummary: _services.downSummary,
      clearServicesSummary: !_services.hasDown,
    );
  }

  void _onConfigChanged() {
    // Applique tout de suite les réglages UI / services — sans recreer l’écran.
    _home.updateConfig(_config);
    _music.updateConfig(_config);
    _ntfy.updateConfig(_config);
    _ntfyInbox.updateConfig(_config);
    _services.updateConfig(_config);
    _restartPeriodicTimers();
    unawaited(_probeServices());
    if (!_pageEnabled(_dashPage)) {
      _dashPage = DashPage.home;
    }
    if (mounted) setState(() {});
    // Debounce le rechargement réseau (évite lag à chaque save portail).
    _configDebounce?.cancel();
    _configDebounce = Timer(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      unawaited(_applyFullBrightness());
      unawaited(_reload());
    });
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

      // Inventaire Maison en arrière-plan (scan cloud seulement si besoin).
      final inv = HouseInventory.instance;
      if (inv.needsEnrich && !inv.enriching) {
        unawaited(inv.ensureEnriched(_home));
      }
      await inv.refreshStatuses(_home);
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

  Future<void> _probeServices() async {
    if (_serviceProbeBusy) return;
    _serviceProbeBusy = true;
    try {
      _services.updateConfig(_config);
      await _services.probeAll();
      _checkServiceDownAlerts();
      final ha = await _haLan.fetch();
      if (mounted && ha.hasData) {
        setState(() {
          _haPrinter = ha.printer;
          _haRouter = ha.router;
        });
      }
    } catch (e) {
      debugPrint('Probe services: $e');
    } finally {
      _serviceProbeBusy = false;
      if (mounted) setState(() {});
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
      var p = await _music.status();
      if (!mounted) return;
      // Garde le volume UI : Spotify renvoie souvent l’ancienne valeur.
      if (_volumeOverride != null) {
        p = p.copyWith(volume: _volumeOverride);
      }
      final prev = _playback;
      // Ignore les micro-variations de progression (évite rebuild / clinotement).
      final same = prev != null &&
          prev.playing == p.playing &&
          prev.title == p.title &&
          prev.artist == p.artist &&
          prev.deviceName == p.deviceName &&
          prev.error == p.error &&
          prev.albumArtUrl == p.albumArtUrl &&
          prev.onNest == p.onNest &&
          ((prev.volume ?? -1) - (p.volume ?? -1)).abs() < 0.02;
      if (same) {
        // En mode paroles : propage le progress pour rattrapage soft
        // (SyncedLyricsView ignore le lag arrière, rattrape seulement l’avance).
        final progressDelta =
            ((prev.progressMs ?? 0) - (p.progressMs ?? 0)).abs();
        if (_lyricsFullscreen && progressDelta >= 400) {
          setState(() => _playback = p);
        } else {
          _playback = p;
        }
        return;
      }
      setState(() => _playback = p);
      _publishRuntime();
    } catch (_) {}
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
            error: e is NestNeedsActivation
                ? '$e'
                : _friendlyUiError(e, fallback: 'Musique indisponible'),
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

  /// Pastilles match (LS / Fribourg) pour la grille semaine agenda.
  List<AgendaSportMarker> _agendaSportMarkers() {
    final now = DateTime.now();
    final out = <AgendaSportMarker>[];
    LsMatch? nextLs;
    for (final m in _lsMatches) {
      if (m.isFinished) continue;
      if (m.date.isBefore(now.subtract(const Duration(hours: 3))) && !m.isLive) {
        continue;
      }
      nextLs = m;
      break;
    }
    if (nextLs != null) {
      out.add(
        AgendaSportMarker(
          date: nextLs.date,
          label: '${nextLs.homeLabel} · ${nextLs.awayLabel}',
          time: nextLs.kickoff,
          hockey: false,
        ),
      );
    }
    HockeyMatch? nextHk;
    for (final m in _hockeyMatches) {
      if (m.isFinished) continue;
      if (m.date.isBefore(now.subtract(const Duration(hours: 3))) && !m.isLive) {
        continue;
      }
      nextHk = m;
      break;
    }
    if (nextHk != null) {
      final home = nextHk.homeShort.isNotEmpty
          ? nextHk.homeShort
          : nextHk.homeName;
      final away = nextHk.awayShort.isNotEmpty
          ? nextHk.awayShort
          : nextHk.awayName;
      out.add(
        AgendaSportMarker(
          date: nextHk.date,
          label: '$home · $away',
          time: nextHk.kickoff,
          hockey: true,
        ),
      );
    }
    return out;
  }

  bool _pageEnabled(DashPage page) {
    final id = page.name;
    for (final p in _config.menuPages) {
      if (p.id == id) return p.enabled || id == 'home';
    }
    return true;
  }

  /// Navigation depuis un bloc accueil (ou rail).
  void _openPage(DashPage page) {
    if (!mounted) return;
    if (!_pageEnabled(page)) return;
    if (page == _dashPage) {
      _armIdle();
      return;
    }
    setState(() {
      _visitedPages.add(page);
      _dashPage = page;
    });
    _publishRuntime();
    _armIdle();
  }

  /// Sortie de veille directe vers une page (sans brief).
  void _openPageFromRest(DashPage page) {
    if (!mounted) return;
    if (!_pageEnabled(page)) return;
    if (_blackout && !_blackoutPeek) {
      _peekFromBlackout();
    }
    setState(() {
      _visitedPages.add(page);
      _dashPage = page;
      _resting = false;
    });
    _publishRuntime();
    _armIdle();
  }

  void _showDoorbellOverlay() {
    if (!mounted) return;
    // Réveille le mural si veille / écran off.
    if (_resting || _displayOff) {
      _wake();
    }
    if (_lyricsFullscreen) {
      setState(() => _lyricsFullscreen = false);
    }
    setState(() => _doorbellOverlay = true);
    _idle?.cancel();
  }

  void _closeDoorbellOverlay() {
    if (!mounted || !_doorbellOverlay) return;
    setState(() => _doorbellOverlay = false);
    _armIdle();
  }

  void _ensureTickerScreenOn() {
    if (_displayOff) {
      _blackoutPeekTimer?.cancel();
      _manualScreenOff = false;
      _blackoutPeek = true;
      unawaited(_backlight.setMax());
    }
    if (_lyricsFullscreen) {
      _lyricsFullscreen = false;
    }
  }

  void _openLiveLsTicker(LsMatch match) {
    if (!mounted) return;
    _ensureTickerScreenOn();
    _liveTickerPoll?.cancel();
    setState(() {
      _liveTickerKind = LiveTickerKind.ls;
      _liveTickerLsId = match.id;
      _liveTickerHockeyId = null;
      _liveTickerDemo = false;
      _liveTickerDemoLs = match.id == null ? match : null;
      _liveTickerDemoHockey = null;
      _liveTickerHockeyEvents = const [];
      _liveTickerLoading = false;
      _liveTickerError = null;
    });
    _idle?.cancel();
    unawaited(_pollLiveScores());
  }

  void _openLiveHockeyTicker(HockeyMatch match) {
    if (!mounted) return;
    _ensureTickerScreenOn();
    setState(() {
      _liveTickerKind = LiveTickerKind.hockey;
      _liveTickerHockeyId = match.id;
      _liveTickerLsId = null;
      _liveTickerDemo = false;
      _liveTickerDemoHockey = match.id == null ? match : null;
      _liveTickerDemoLs = null;
      _liveTickerHockeyEvents = const [];
      _liveTickerLoading = true;
      _liveTickerError = null;
    });
    _idle?.cancel();
    unawaited(_refreshLiveHockeyTicker());
    _liveTickerPoll?.cancel();
    _liveTickerPoll = Timer.periodic(const Duration(seconds: 5), (_) {
      unawaited(_refreshLiveHockeyTicker());
      unawaited(_pollLiveScores());
    });
  }

  Future<void> _refreshSki({bool force = false}) async {
    try {
      final races = await _skiService.fetchWorldCup(force: force);
      if (!mounted || _skiLiveForced) return;
      setState(() {
        _skiRaces = races;
        _skiError = null;
      });
    } catch (e) {
      debugPrint('Ski alpin: $e');
    }
  }

  void _openSkiOverlay(AlpineSkiRace race, {bool demo = false}) {
    if (!mounted) return;
    _ensureTickerScreenOn();
    setState(() {
      _skiOverlay = race;
      _skiOverlayDemo = demo;
    });
    _idle?.cancel();
    if (!demo) unawaited(_pollLiveScores());
  }

  void _closeSkiOverlay() {
    if (!mounted || !_skiOverlayOpen) return;
    setState(() {
      _skiOverlay = null;
      _skiOverlayDemo = false;
    });
    _armIdle();
  }

  void _openLiveSwissTicker() {
    if (!mounted || _swissLive == null) return;
    _ensureTickerScreenOn();
    _liveTickerPoll?.cancel();
    setState(() {
      _liveTickerKind = LiveTickerKind.swiss;
      _liveTickerLsId = null;
      _liveTickerHockeyId = null;
      _liveTickerDemo = false;
      _liveTickerDemoLs = null;
      _liveTickerDemoHockey = null;
      _liveTickerHockeyEvents = const [];
      _liveTickerLoading = false;
      _liveTickerError = null;
    });
    _idle?.cancel();
    unawaited(_pollLiveScores());
  }

  void _showLiveTickerFromPortal(String team) {
    final t = team.trim().toLowerCase();
    if (t == 'fribourg' || t == 'fri' || t == 'hockey') {
      HockeyMatch? live;
      for (final m in _hockeyMatches) {
        if (m.isLive) {
          live = m;
          break;
        }
      }
      if (live != null) {
        _openLiveHockeyTicker(live);
        return;
      }
      _ensureTickerScreenOn();
      _liveTickerPoll?.cancel();
      setState(() {
        _liveTickerKind = LiveTickerKind.hockey;
        _liveTickerDemo = true;
        _liveTickerLsId = null;
        _liveTickerHockeyId = 'demo-fri-live';
        _liveTickerDemoHockey = demoLiveHockeyMatch();
        _liveTickerDemoLs = null;
        _liveTickerHockeyEvents = demoLiveHockeyTicker();
        _liveTickerLoading = false;
        _liveTickerError = null;
      });
      _idle?.cancel();
      return;
    }
    LsMatch? live;
    for (final m in _lsMatches) {
      if (m.isLive) {
        live = m;
        break;
      }
    }
    if (live != null) {
      _openLiveLsTicker(live);
      return;
    }
    _ensureTickerScreenOn();
    _liveTickerPoll?.cancel();
    setState(() {
      _liveTickerKind = LiveTickerKind.ls;
      _liveTickerDemo = true;
      _liveTickerLsId = 'demo-ls-live';
      _liveTickerHockeyId = null;
      _liveTickerDemoLs = demoLiveLsMatch();
      _liveTickerDemoHockey = null;
      _liveTickerHockeyEvents = const [];
      _liveTickerLoading = false;
      _liveTickerError = null;
    });
    _idle?.cancel();
  }

  Future<void> _refreshLiveHockeyTicker() async {
    if (_liveTickerDemo || _liveTickerKind != LiveTickerKind.hockey) return;
    final id = (_liveTickerHockeyId ?? '').trim();
    if (id.isEmpty) {
      if (!mounted) return;
      setState(() {
        _liveTickerLoading = false;
        _liveTickerError = 'Ticker hockey indisponible pour ce match.';
      });
      return;
    }
    try {
      final events = await _hockeyService.fetchGameTicker(id);
      if (!mounted || _liveTickerHockeyId != id) return;
      setState(() {
        _liveTickerHockeyEvents = events;
        _liveTickerLoading = false;
        _liveTickerError = null;
      });
    } catch (_) {
      if (!mounted || _liveTickerHockeyId != id) return;
      setState(() {
        _liveTickerLoading = false;
        if (_liveTickerHockeyEvents.isEmpty) {
          _liveTickerError = 'Ticker hockey momentanément indisponible.';
        }
      });
    }
  }

  void _closeLiveTicker() {
    if (!mounted || !_liveTickerOpen) return;
    _liveTickerPoll?.cancel();
    _liveTickerPoll = null;
    setState(() {
      _liveTickerKind = null;
      _liveTickerLsId = null;
      _liveTickerHockeyId = null;
      _liveTickerDemo = false;
      _liveTickerDemoLs = null;
      _liveTickerDemoHockey = null;
      _liveTickerHockeyEvents = const [];
      _liveTickerLoading = false;
      _liveTickerError = null;
    });
    _armIdle();
  }

  LsMatch? get _resolvedTickerLs {
    if (_liveTickerDemoLs != null) return _liveTickerDemoLs;
    final id = _liveTickerLsId;
    if (id != null) {
      for (final m in _lsMatches) {
        if (m.id == id) return m;
      }
    }
    for (final m in _lsMatches) {
      if (m.isLive) return m;
    }
    return null;
  }

  HockeyMatch? get _resolvedTickerHockey {
    if (_liveTickerDemoHockey != null &&
        (_liveTickerDemo || _liveTickerHockeyId == null)) {
      return _liveTickerDemoHockey;
    }
    final id = _liveTickerHockeyId;
    if (id != null) {
      for (final m in _hockeyMatches) {
        if (m.id == id) return m;
      }
    }
    return _liveTickerDemoHockey;
  }

  void _openMusicFromRest() => _openPageFromRest(DashPage.music);

  void _openNextEventFromRest() {
    final event = AgendaHelpers.nextEvent(_events, _now);
    if (event == null) {
      _openPageFromRest(DashPage.agenda);
      return;
    }
    if (!mounted) return;
    if (_blackout && !_blackoutPeek) {
      _peekFromBlackout();
    }
    setState(() => _resting = false);
    _publishRuntime();
    _armIdle();
    unawaited(_showEventDetail(event));
  }

  Future<void> _showEventDetail(CalendarEvent event) {
    final label = _config.homeLabel.trim().isEmpty
        ? 'Bercher'
        : _config.homeLabel.trim();
    return showEventDetailSheet(
      context,
      event: event,
      homeLat: _config.latitude,
      homeLon: _config.longitude,
      homeLabel: label,
    );
  }

  Future<void> _boot() async {
    await _backlight.discover();
    _screenBrightness = 1.0;
    if (_backlight.available) {
      await _backlight.setMax();
    }
    // Corrige un Nest renommé par erreur (ex. chambre Benjamin).
    final nest = _config.nestDeviceName.trim().toLowerCase();
    if (nest.contains('chambre') || nest.isEmpty) {
      unawaited(
        widget.controller.replace(_config.copyWith(nestDeviceName: 'Salon')),
      );
    }
    await _applyBlackout();
    unawaited(_probeServices());
    final seed = widget.seed;
    final sportsReady = seed != null &&
        (seed.lsMatches.isNotEmpty ||
            seed.hockeyMatches.isNotEmpty ||
            seed.nlStandings.isNotEmpty ||
            seed.sslStandings.isNotEmpty);
    // Prefetch splash déjà fait — ne recharge que ce qui manque.
    if (seed == null) {
      await _reload();
      await _syncClimate();
      await _syncDevices(includeClimate: false);
    } else {
      if (!sportsReady) unawaited(_reloadSports(force: true));
      if (!seed.devicesReady) unawaited(_syncDevices(includeClimate: false));
    }
    unawaited(_refreshBriefCache());
  }

  /// Matchs LS, matchs Gottéron et classement NL (throttle ~10 min, sauf orce).
  Future<void> _reloadSports({bool force = false}) async {
    if (_sportsLoading) return;
    final last = _sportsFetchedAt;
    final hasData = _lsMatches.isNotEmpty &&
        _hockeyMatches.isNotEmpty &&
        _nlStandings.isNotEmpty &&
        _sslStandings.isNotEmpty &&
        _skiRaces.isNotEmpty;
    if (!force &&
        hasData &&
        last != null &&
        DateTime.now().difference(last) < const Duration(minutes: 10)) {
      return;
    }
    _sportsLoading = true;
    try {
      await Future.wait([
        () async {
          try {
            final ls = await _lsService.fetch();
            if (mounted) {
              _detectGoals(lsMatches: ls, hockeyMatches: _hockeyMatches);
              setState(() {
                _lsMatches = ls;
                _lsError = null;
              });
            }
          } catch (error) {
            debugPrint('Lausanne-Sport: $error');
            if (mounted) {
              setState(
                () => _lsError = _friendlyUiError(
                  error,
                  fallback: 'Matchs indisponibles',
                ),
              );
            }
          }
        }(),
        () async {
          try {
            final games = await _hockeyService.fetchFribourgGames();
            if (mounted) {
              _detectGoals(lsMatches: _lsMatches, hockeyMatches: games);
              setState(() {
                _hockeyMatches = games;
                _hockeyError = null;
              });
            }
          } catch (error) {
            debugPrint('Fribourg-Gottéron: $error');
            if (mounted) {
              setState(
                () => _hockeyError = _friendlyUiError(
                  error,
                  fallback: 'Matchs indisponibles',
                ),
              );
            }
          }
        }(),
        () async {
          try {
            final rows = await _hockeyService.fetchStandings();
            if (mounted) {
              setState(() {
                _nlStandings = rows;
                _nlError = null;
              });
            }
          } catch (error) {
            debugPrint('Classement NL: $error');
            if (mounted) {
              setState(
                () => _nlError = _friendlyUiError(
                  error,
                  fallback: 'Classement indisponible',
                ),
              );
            }
          }
        }(),
        () async {
          try {
            final rows = await _sslService.fetchStandings();
            if (mounted) {
              setState(() {
                _sslStandings = rows;
                _sslError = null;
              });
            }
          } catch (error) {
            debugPrint('Classement Super League: $error');
            if (mounted) {
              setState(
                () => _sslError = _friendlyUiError(
                  error,
                  fallback: 'Classement indisponible',
                ),
              );
            }
          }
        }(),
        () async {
          try {
            final races = await _skiService.fetchWorldCup(force: true);
            if (mounted && !_skiLiveForced) {
              setState(() {
                _skiRaces = races;
                _skiError = null;
              });
            }
          } catch (error) {
            debugPrint('Ski alpin: $error');
            if (mounted) {
              setState(
                () => _skiError = _friendlyUiError(
                  error,
                  fallback: 'Courses indisponibles',
                ),
              );
            }
          }
        }(),
      ]);
      _sportsFetchedAt = DateTime.now();
    } finally {
      _sportsLoading = false;
    }
  }

  Future<void> _reload() async {
    unawaited(_reloadSports());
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
      final result = await _calendar.fetchDetailed(_config);
      if (mounted) {
        setState(() {
          // Garde l’ancien agenda si tous les iCal ont échoué.
          if (result.events.isNotEmpty || _events.isEmpty) {
            _events = AgendaHelpers.dedupeIdentical(result.events);
          }
          _calendarErrors = result.errors;
          _usingDemoCalendar = !_config.hasCalendars;
          _eventsFetchedAt = DateTime.now();
        });
      }
    } catch (error) {
      debugPrint('Calendrier: $error');
      if (mounted) {
        setState(() {
          _calendarErrors = [
            CalendarService.friendlyError('Agenda', error),
          ];
        });
      }
    }
  }

  /// Toujours 100 % sauf extinction totale (blackout / écran off manuel).
  Future<void> _applyFullBrightness() async {
    if (_displayOff) {
      await _backlight.setOff();
      return;
    }
    if ((_screenBrightness - 1.0).abs() > 0.01) {
      _screenBrightness = 1.0;
      if (mounted) setState(() {});
    }
    await _backlight.setMax();
  }


  Future<void> _applyBlackout() async {
    final scheduled = _config.isBlackoutActive(_now);
    // Mode paroles : ne pas éteindre l’écran (sinon tactile « mort »).
    if (_lyricsFullscreen) {
      if (_blackout && !_blackoutPeek) {
        if (mounted) {
          setState(() {
            _blackoutPeek = true;
            _resting = false;
          });
        }
        await _backlight.setMax();
      }
      return;
    }
    final active = scheduled;
    if (active == _blackout) {
      if (active && !_blackoutPeek) {
        await _backlight.setOff();
      }
      return;
    }
    if (!mounted) return;
    if (active) {
      _dismissOverlays();
    }
    setState(() {
      _blackout = active;
      if (active) {
        _resting = true;
        _blackoutPeek = false;
        _dashPage = DashPage.home;
        _systemMenuOpen = false;
      }
    });
    if (active) {
      await _backlight.setOff();
    } else {
      _blackoutPeekTimer?.cancel();
      _blackoutPeek = false;
      await _applyFullBrightness();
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
    unawaited(_applyFullBrightness());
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
    // Paroles plein écran : pas de veille.
    if (_lyricsFullscreen) return;
    if (_liveTickerOpen) return;
    if (_skiOverlayOpen) return;
    _idle = Timer(Duration(seconds: _config.idleSeconds), () {
      if (!mounted) return;
      if (_lyricsFullscreen) return;
      if (_liveTickerOpen) return;
      if (_skiOverlayOpen) return;
      if (_displayOff) return;
      _goToRest();
      if (_blackout) {
        setState(() => _blackoutPeek = false);
        unawaited(_backlight.setOff());
      }
    });
  }

  void _openLyricsFullscreen() {
    _idle?.cancel();
    _blackoutPeekTimer?.cancel();
    if (!mounted) return;
    setState(() {
      _lyricsFullscreen = true;
      _manualScreenOff = false;
      // Si extinction déjà active : rallume pour les paroles.
      if (_blackout) {
        _blackoutPeek = true;
        _resting = false;
      }
    });
    unawaited(_backlight.setMax());
    _restartPeriodicTimers();
    unawaited(_pollMusic());
  }

  void _closeLyricsFullscreen() {
    if (!mounted) return;
    setState(() => _lyricsFullscreen = false);
    _restartPeriodicTimers();
    if (!_resting) _armIdle();
    // Rattrape l’extinction planifiée si on est encore dans la plage.
    unawaited(_applyBlackout());
  }

  /// Ferme menus / dialogues avant la veille (sinon ils restent devant).
  void _dismissOverlays() {
    if (_systemMenuOpen || _topPull != 0 || _pullingFromTop) {
      _systemMenuOpen = false;
      _topPull = 0;
      _pullingFromTop = false;
    }
    final nav = Navigator.maybeOf(context, rootNavigator: true);
    if (nav != null && nav.canPop()) {
      nav.popUntil((route) => route.isFirst);
    }
    if (_liveTickerOpen) {
      _liveTickerPoll?.cancel();
      _liveTickerPoll = null;
      _liveTickerKind = null;
      _liveTickerLsId = null;
      _liveTickerHockeyId = null;
      _liveTickerDemo = false;
      _liveTickerDemoLs = null;
      _liveTickerDemoHockey = null;
      _liveTickerHockeyEvents = const [];
      _liveTickerLoading = false;
      _liveTickerError = null;
    }
    if (_skiOverlayOpen) {
      _skiOverlay = null;
      _skiOverlayDemo = false;
    }
  }

  void _goToRest() {
    if (!mounted) return;
    if (_lyricsFullscreen) return;
    _dismissOverlays();
    setState(() {
      _resting = true;
      _systemMenuOpen = false;
      _topPull = 0;
      _pullingFromTop = false;
    });
    _publishRuntime();
  }

  void _wake() {
    final fromSleep = _resting || _displayOff;
    final wasManualOff = _manualScreenOff;
    if (_manualScreenOff) {
      _manualScreenOff = false;
    }
    if (_blackout && !_blackoutPeek) {
      // Plage d’extinction planifiée : peek temporaire.
      _peekFromBlackout();
    } else if (wasManualOff) {
      // Écran off manuel : retour programme, écran allumé pour de bon.
      unawaited(_applyFullBrightness());
    }
    if (fromSleep) {
      _dismissOverlays();
      setState(() {
        _resting = false;
        _lyricsFullscreen = false;
        _dashPage = DashPage.home; // toujours l’accueil au réveil
        _systemMenuOpen = false;
        _topPull = 0;
        _pullingFromTop = false;
      });
      _publishRuntime();
      // Relecture immédiate des lampes (état souvent changé pendant la veille).
      unawaited(_syncDevices(includeClimate: false));
    }
    _armIdle();
  }

  /// Bouton menu : éteint l’écran ; un touch rallume + accueil.
  void _screenOffManual() {
    _idle?.cancel();
    _blackoutPeekTimer?.cancel();
    if (!mounted) return;
    setState(() {
      _manualScreenOff = true;
      _resting = true;
      _lyricsFullscreen = false;
      _systemMenuOpen = false;
      _topPull = 0;
      _pullingFromTop = false;
      _dashPage = DashPage.home;
    });
    unawaited(_backlight.setOff());
    _publishRuntime();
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

  void _openSystemMenu() {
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
    _services.removeListener(_onServicesChanged);
    widget.runtime.unbind(this);
    unawaited(_ntfyInbox.stop());
    _blackoutPeekTimer?.cancel();
    _tick?.cancel();
    _idle?.cancel();
    _refresh?.cancel();
    _deviceSync?.cancel();
    _serviceProbe?.cancel();
    _sportsRefresh?.cancel();
    _liveScorePoll?.cancel();
    _liveTickerPoll?.cancel();
    _climateSync?.cancel();
    _musicPoll?.cancel();
    _bindWatchdog?.cancel();
    _configDebounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (event) {
        // Paroles plein écran : pas de veille idle, mais toujours
        // pouvoir rallumer si l’extinction a coupé le backlight.
        if (_doorbellOverlay || _liveTickerOpen || _skiOverlayOpen) {
          _idle?.cancel();
          if (_displayOff) {
            _blackoutPeekTimer?.cancel();
            setState(() {
              _manualScreenOff = false;
              _blackoutPeek = true;
            });
            unawaited(_backlight.setMax());
          }
          return;
        }
        if (_lyricsFullscreen) {
          _idle?.cancel();
          if (_displayOff) {
            // Pas de _wake() (peek timer + accueil) : juste rallumer.
            _blackoutPeekTimer?.cancel();
            setState(() {
              _manualScreenOff = false;
              _blackoutPeek = true;
              _resting = false;
            });
            unawaited(_backlight.setMax());
          }
          return;
        }
        final inRestUi = _resting && !_displayOff;
        // En veille : ne pas réveiller au premier contact (bulle musique).
        // Écran off (manuel ou blackout) : tout tap réveille.
        if (!inRestUi || _displayOff) {
          _wake();
        }
        if (!_systemMenuOpen && event.position.dy <= 56) {
          _pullingFromTop = true;
        }
      },
      onPointerMove: (event) {
        if (_systemMenuOpen) return;
        if (_pullingFromTop) {
          final dy = event.delta.dy;
          if (dy == 0) return;
          setState(() {
            _topPull = (_topPull + dy).clamp(0, 220);
          });
        }
      },
      onPointerUp: (_) => _endTopPull(),
      onPointerCancel: (_) => _endTopPull(),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Transition veille sans fade : évite un flash des blocs verre.
          AnimatedSwitcher(
            duration: Duration.zero,
            child: _resting
                ? RestScreen(
                    key: ValueKey(
                      _displayOff ? 'black' : 'rest',
                    ),
                    now: _now,
                    dimmed: false,
                    blackout: _displayOff,
                    weather: _weatherData,
                    roomTemp: _home.roomTemperature,
                    roomHumidity: _home.roomHumidity,
                    nextEvent: AgendaHelpers.nextEvent(_events, _now),
                    upcomingEvents: _upcomingAfterNext(_events, _now),
                    todayEvents: _todayEvents(_events, _now),
                    todayEventCount: _todayEvents(_events, _now).length,
                    dayContext: _config.contextForDate(_now),
                    presencePlace: _config.presencePlace,
                    playback: _playback,
                    leaveAt: _morningBrief?.leaveAt ?? _cachedLeaveAt,
                    leaveHomeLabel: _config.homeLabel,
                    showClimate: false, // climat retiré du mural
                    showWeather: _config.restShowWeather,
                    showNextEvent: _config.restShowNextEvent,
                    showSnow: _config.restShowSnow,
                    wallpaperId: _config.wallpaperId,
                    lsMatches: _lsMatches,
                    hockeyMatches: _hockeyMatches,
                    swissLive: _swissLive,
                    skiLive: _skiLiveRaces,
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
                    onLyricsFullscreen: _openLyricsFullscreen,
                    onOpenWeather: () => _openPageFromRest(DashPage.weather),
                    onOpenAgenda: _openNextEventFromRest,
                    onOpenSports: () => _openPageFromRest(DashPage.sports),
                    onOpenLiveLs: _openLiveLsTicker,
                    onOpenLiveHockey: _openLiveHockeyTicker,
                    onOpenLiveSwiss: _openLiveSwissTicker,
                    onOpenLiveSki: _openSkiOverlay,
                    onOpenServices: () => _openPageFromRest(DashPage.services),
                    serviceAlert: _services.downSummary,
                    serviceDownNames: _services.downNames,
                  )
                : KeyedSubtree(
                    key: const ValueKey('dash'),
                    child: _dashboard(),
                  ),
          ),
          if (_doorbellOverlay)
            Positioned.fill(
              child: DoorbellOverlay(
                preview: true,
                onClose: _closeDoorbellOverlay,
              ),
            ),
          if (_skiOverlayOpen && !_doorbellOverlay)
            Positioned.fill(
              child: AlpineSkiOverlay(
                race: _skiOverlay!,
                demo: _skiOverlayDemo,
                onClose: _closeSkiOverlay,
              ),
            ),
          if (_liveTickerOpen && !_doorbellOverlay && !_skiOverlayOpen)
            Positioned.fill(
              child: LiveMatchTickerOverlay(
                kind: _liveTickerKind!,
                onClose: _closeLiveTicker,
                ls: _liveTickerKind == LiveTickerKind.ls
                    ? _resolvedTickerLs
                    : null,
                hockey: _liveTickerKind == LiveTickerKind.hockey
                    ? _resolvedTickerHockey
                    : null,
                swiss: _liveTickerKind == LiveTickerKind.swiss
                    ? _swissLive
                    : null,
                hockeyEvents: _liveTickerHockeyEvents,
                loading: _liveTickerLoading,
                error: _liveTickerError,
                demo: _liveTickerDemo,
              ),
            ),
          if (_lyricsFullscreen)
            Positioned.fill(
              child: LyricsFullscreen(
                playback: _playback,
                busy: _musicBusy,
                onClose: _closeLyricsFullscreen,
                onPlayPause: () {
                  final wasPlaying = _playback?.playing == true;
                  _optimisticPlayback(
                    (p) => p.copyWith(playing: !wasPlaying),
                  );
                  unawaited(
                    _musicAction(
                      () => _music.playToggle(currentlyPlaying: wasPlaying),
                      blockUi: false,
                    ),
                  );
                },
                onPrevious: () => unawaited(
                  _musicAction(_music.previous, blockUi: false),
                ),
                onNext: () => unawaited(
                  _musicAction(_music.next, blockUi: false),
                ),
                onStop: () {
                  _optimisticPlayback(
                    (p) => p.copyWith(playing: false, clearTrack: true),
                  );
                  unawaited(_musicAction(_music.stop, blockUi: false));
                },
                onVolumeChanged: (ratio) {
                  if (_playback == null) return;
                  _volumeOverride = ratio;
                  setState(() {
                    _playback = _playback!.copyWith(volume: ratio);
                  });
                },
                onVolumeCommit: (ratio) {
                  if (_playback == null) return;
                  _volumeOverride = ratio;
                  setState(() {
                    _playback = _playback!.copyWith(volume: ratio);
                  });
                  // Pas de poll immédiat : Spotify renvoie parfois l’ancien volume.
                  unawaited(
                    _musicAction(
                      () => _music.setVolume(ratio),
                      blockUi: false,
                      pollAfter: false,
                    ),
                  );
                },
                onSeek: (positionMs) {
                  _optimisticPlayback(
                    (p) => p.copyWith(progressMs: positionMs),
                  );
                  unawaited(
                    _musicAction(
                      () => _music.seekTo(positionMs),
                      blockUi: false,
                      pollAfter: false,
                    ),
                  );
                },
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
              healthWifi: _health?.wifiLabel,
              healthAdmin: _health?.adminUrl,
              healthTime: _health?.timeLabel,
              lastNotification: _lastNotify,
              onClose: _closeSystemMenu,
              onScreenOff: _screenOffManual,
              onPowerOff: () => unawaited(_powerOff()),
              onReboot: () => unawaited(_reboot()),
              onRestartApp: () => unawaited(_restartApp()),
              onRefresh: () {
                unawaited(_reload());
                unawaited(_syncDevices());
                _closeSystemMenu();
              },
            ),
          if (_goalTeam != null)
            Positioned.fill(
              child: GoalOverlay(
                key: ValueKey('goal-$_goalAnimKey'),
                team: _goalTeam!,
                scoreLabel: _goalScoreLabel,
                subtitle: _goalSubtitle,
                scorerName: _goalScorer,
                teamName: _goalTeamName,
                logoUrl: _goalLogoUrl,
                onDone: _clearGoalCelebration,
              ),
            ),
          if (_goalTeam == null && _activeMatchEvent != null)
            Positioned.fill(
              child: MatchEventOverlay(
                key: ValueKey('mevt-$_matchEventAnimKey'),
                kind: _activeMatchEvent!.kind,
                playerPrimary: _activeMatchEvent!.playerPrimary,
                playerSecondary: _activeMatchEvent!.playerSecondary,
                teamName: _activeMatchEvent!.teamName,
                minute: _activeMatchEvent!.minute,
                detail: _activeMatchEvent!.detail,
                scoreLabel: _activeMatchEvent!.scoreLabel,
                homeLabel: _activeMatchEvent!.homeLabel,
                awayLabel: _activeMatchEvent!.awayLabel,
                homeLogoUrl: _activeMatchEvent!.homeLogoUrl,
                awayLogoUrl: _activeMatchEvent!.awayLogoUrl,
                onDone: _clearMatchEvent,
              ),
            ),
          if (_goalTeam == null &&
              _activeMatchEvent == null &&
              _activeNotify != null)
            Positioned.fill(
              child: NotifyOverlay(
                key: ValueKey('notify-$_notifyAnimKey'),
                notification: _activeNotify!,
                onDone: _clearNotify,
                onAction: _onNotifyAction,
              ),
            ),
        ],
      ),
    );
  }

  void _endTopPull() {
    if (_systemMenuOpen) return;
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

  /// Messages UI lisibles — jamais de TimeoutException / stack brut.
  String _friendlyUiError(Object error, {required String fallback}) {
    var s = '$error';
    while (s.startsWith('Bad state: ')) {
      s = s.substring('Bad state: '.length);
    }
    final lower = s.toLowerCase();
    if (lower.contains('timeout')) {
      return 'Délai dépassé — réessaie dans un instant';
    }
    if (lower.contains('socket') ||
        lower.contains('network') ||
        lower.contains('failed host lookup')) {
      return 'Pas de réseau';
    }
    if (lower.contains('handshake') || lower.contains('certificate')) {
      return 'Connexion sécurisée impossible';
    }
    if (RegExp(r'exception|error:', caseSensitive: false).hasMatch(s) &&
        s.length > 60) {
      return fallback;
    }
    if (s.length > 90) return fallback;
    return s.isEmpty ? fallback : s;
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
    return AtmosphereMood.day;
  }

  void _enterRest() {
    _goToRest();
  }

  Widget _homeColumn({bool compact = false}) {
    return HomePanel(
      compact: compact,
      home: _home,
      busyId: _busyDeviceId,
      errorMessage: _deviceError,
      onDismissError: () => setState(() => _deviceError = null),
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
      onAdjustLight: (_) {
        unawaited(showHouseControlSheet(context, home: _home));
      },
    );
  }

  Widget _musicBar() {
    return MusicBar(
      playback: _playback,
      busy: _musicBusy,
      onOpen: () => _openPage(DashPage.music),
      onStart: () => unawaited(_musicAction(_music.startMusic)),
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
    );
  }

  Widget _homeOverview() {
    final showWeather = _config.showWeather;
    final showCalendar = _config.showCalendar;
    final showHome = _config.showHome;
    final showMusic = _config.showMusic;
    final musicActive = showMusic &&
        _playback != null &&
        (_playback!.playing || _playback!.hasTrack);

    // Accueil : horloge dans l’en-tête ; météo sous lumières ; agenda jusqu’aux matchs.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: 7,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 280,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (showMusic) ...[
                      _musicBar(),
                      SizedBox(height: musicActive ? 8 : 10),
                    ],
                    if (showHome) _homeColumn(compact: true),
                    if (showHome && showWeather) const SizedBox(height: 10),
                    if (showWeather)
                      Expanded(
                        child: WeatherPanel(
                          week: true,
                          weather: _weatherData,
                          placeName: _weatherPlaceName(),
                          staleLabel: _ageLabel(_weatherFetchedAt),
                          onOpen: () => _openPage(DashPage.weather),
                        ),
                      )
                    else
                      const Spacer(),
                  ],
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
                    errors: _calendarErrors,
                    onOpen: () => _openPage(DashPage.agenda),
                    onEventTap: (e) => unawaited(_showEventDetail(e)),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 168,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 5,
                child: LsFixturesPanel(
                  matches: _lsMatches,
                  error: _lsError,
                  maxRows: 4,
                  onOpen: () => _openPage(DashPage.sports),
                  onLiveMatch: _openLiveLsTicker,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 4,
                child: RoombaStrip(
                  status: _roomba ??
                      const RoombaStatus(name: 'Roomba', state: ''),
                  loading: _roomba == null || !_roomba!.hasData,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 5,
                child: HockeyFixturesPanel(
                  matches: _hockeyMatches,
                  error: _hockeyError,
                  maxRows: 4,
                  onOpen: () => _openPage(DashPage.sports),
                  onLiveMatch: _openLiveHockeyTicker,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPageContent(DashPage page) {
    return switch (page) {
      DashPage.home => _homeOverview(),
      DashPage.agenda => AgendaPage(
          events: _events,
          now: _now,
          usingDemo: _usingDemoCalendar,
          errors: _calendarErrors,
          onRefresh: () => unawaited(_reload()),
          sportMarkers: _agendaSportMarkers(),
          homeLat: _config.latitude,
          homeLon: _config.longitude,
          homeLabel: _config.homeLabel.trim().isEmpty
              ? 'Bercher'
              : _config.homeLabel.trim(),
        ),
      DashPage.weather => WeatherPage(
          config: _config,
          homeSeed: _weatherData,
          homePlaceName: _weatherPlaceName(),
        ),
      DashPage.music => MusicPage(
          key: ValueKey(
            'music-pl-${_config.spotifyVisiblePlaylistIds.join(',')}-'
            '${_config.spotifyShowLiked}-${_music.lastSpotifyUserLabel ?? ''}',
          ),
          playback: _playback,
          busy: _musicBusy,
          nestName: _config.nestDeviceName.trim().isEmpty
              ? 'Salon'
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
            _volumeOverride = ratio;
            setState(() {
              _playback = _playback!.copyWith(volume: ratio);
            });
          },
          onVolumeCommit: (ratio) {
            if (_playback == null) return;
            _volumeOverride = ratio;
            setState(() {
              _playback = _playback!.copyWith(volume: ratio);
            });
            unawaited(
              _musicAction(
                () => _music.setVolume(ratio),
                blockUi: false,
                pollAfter: false,
              ),
            );
          },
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
          onLyricsFullscreen: _openLyricsFullscreen,
          lyricsFullscreenActive: _lyricsFullscreen,
        ),
      DashPage.sports => SportsPage(
          lsMatches: _lsMatches,
          lsError: _lsError,
          sslStandings: _sslStandings,
          sslError: _sslError,
          hockeyMatches: _hockeyMatches,
          hockeyError: _hockeyError,
          nlStandings: _nlStandings,
          nlError: _nlError,
          skiRaces: _skiRaces,
          skiError: _skiError,
          onLiveLs: _openLiveLsTicker,
          onLiveHockey: _openLiveHockeyTicker,
          onLiveSki: _openSkiOverlay,
        ),
      DashPage.nala => const NalaPage(),
      DashPage.announce => AnnouncePage(
          announcements: _config.announcements,
          configured: _config.ntfyConfigured,
          onSend: (preset) async {
            _ntfyInbox.suppressTitle(preset.title);
            await _ntfy.sendPreset(preset);
          },
        ),
      DashPage.services => ServicesPage(
          statuses: _services.statuses,
          refreshing: _serviceProbeBusy,
          onRefresh: () => unawaited(_probeServices()),
          printer: _haPrinter,
          router: _haRouter,
          roomba: _roomba,
          roombaLoading: _roomba == null || !_roomba!.hasData,
        ),
    };
  }

  /// Garde les pages visitées en mémoire (Offstage) → switch rail sans rebuild lourd.
  Widget _pageBody() {
    final pages = _visitedPages.toList(growable: false);
    return Stack(
      fit: StackFit.expand,
      children: [
        for (final page in pages)
          Offstage(
            offstage: page != _dashPage,
            child: TickerMode(
              enabled: page == _dashPage,
              child: RepaintBoundary(
                child: KeyedSubtree(
                  key: ValueKey(page),
                  child: _buildPageContent(page),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _dashboard() {
    final place =
        _config.homeLabel.trim().isEmpty ? 'Bercher' : _config.homeLabel;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: PhotoBackdrop(
        wallpaperId: _config.wallpaperId,
        snow: _config.restShowSnow,
        child: Atmosphere(
          mood: _atmosphereMood,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                RepaintBoundary(
                  child: DashSideRail(
                    page: _dashPage,
                    onSelect: _openPage,
                    onRest: _enterRest,
                    menuPages: _config.menuPages,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    children: [
                      DashHeader(
                        place: place,
                        now: _now,
                        showSeconds: _config.showClockSeconds,
                        pageTitle: _dashPage == DashPage.home
                            ? null
                            : _dashPage.title,
                      ),
                      const SizedBox(height: 12),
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

class _QueuedMatchEvent {
  const _QueuedMatchEvent({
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
}