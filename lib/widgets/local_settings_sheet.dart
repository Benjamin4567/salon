import 'dart:async';

import 'package:flutter/material.dart';

import '../models.dart';
import '../services/app_version.dart';
import '../services/config_controller.dart';
import '../services/wifi_service.dart';
import '../theme.dart';

/// Paramètres locaux complets depuis le menu système.
class LocalSettingsSheet extends StatefulWidget {
  const LocalSettingsSheet({
    super.key,
    required this.controller,
    required this.onClose,
    required this.onSaved,
  });

  final ConfigController controller;
  final VoidCallback onClose;
  final VoidCallback onSaved;

  @override
  State<LocalSettingsSheet> createState() => _LocalSettingsSheetState();
}

enum _SettingsTab {
  display,
  screen,
  place,
  brief,
  calendars,
  music,
  more,
  wifi,
}

class _LocalSettingsSheetState extends State<LocalSettingsSheet> {
  final _wifi = WifiService();
  _SettingsTab _tab = _SettingsTab.display;

  late final TextEditingController _lat;
  late final TextEditingController _lon;
  late final TextEditingController _timezone;
  late final TextEditingController _password;
  late final TextEditingController _nest;
  late final TextEditingController _playlist;
  late final TextEditingController _idle;
  late final TextEditingController _nightDim;
  late final TextEditingController _morning;
  late final TextEditingController _blackoutStart;
  late final TextEditingController _blackoutEnd;
  late final TextEditingController _blackoutPeek;
  late final TextEditingController _homeLabel;
  late final TextEditingController _homeAddress;
  late final TextEditingController _schoolAddress;
  late final TextEditingController _workAddress;
  late final TextEditingController _schoolStart;
  late final TextEditingController _workStart;
  late final TextEditingController _commuteMargin;
  late final TextEditingController _briefEnd;
  late final TextEditingController _partyUrl;
  late final TextEditingController _dataRefresh;
  late final TextEditingController _deviceSync;
  late final TextEditingController _climateRefresh;
  late final TextEditingController _musicPoll;
  late final TextEditingController _nightBright;
  late final TextEditingController _dndBright;
  late final TextEditingController _dayBright;
  late final TextEditingController _frameoSlide;
  late final TextEditingController _frameoFade;

  bool _blackoutEnabled = false;
  bool _showDayStrip = true;
  bool _showMusic = true;
  bool _showWeather = true;
  bool _showCalendar = true;
  bool _showClimate = true;
  bool _showHome = true;
  bool _showParty = true;
  bool _showLsMatches = true;
  bool _showClockSeconds = true;
  bool _briefEnabled = true;
  bool _autoShowMorningBrief = true;
  bool _restShowClimate = true;
  bool _restShowWeather = true;
  bool _restShowNextEvent = true;
  bool _frameoShuffle = false;
  bool _frameoShowClock = true;
  String _restMode = 'frameo';
  bool _vacationMode = false;
  String _presenceMode = 'live';
  List<String> _weekdayPlan = List<String>.from(AppConfig.defaultWeekdayPlan);
  List<_CalDraft> _calendars = [];

  Map<String, dynamic>? _wifiStatus;
  List<Map<String, dynamic>> _networks = const [];
  String? _selectedSsid;
  bool _busy = false;
  String? _message;
  bool _ok = false;
  Timer? _saveDebounce;
  bool _autoSaving = false;
  bool _listenersReady = false;

  static const bercherLat = 46.6921;
  static const bercherLon = 6.7085;
  static const _dayLabels = [
    'Lun',
    'Mar',
    'Mer',
    'Jeu',
    'Ven',
    'Sam',
    'Dim',
  ];

  @override
  void initState() {
    super.initState();
    final c = widget.controller.config;
    _lat = TextEditingController(text: c.latitude.toStringAsFixed(4));
    _lon = TextEditingController(text: c.longitude.toStringAsFixed(4));
    _timezone = TextEditingController(text: c.timezone);
    _password = TextEditingController();
    _nest = TextEditingController(text: c.nestDeviceName);
    _playlist = TextEditingController(text: c.spotifyPlaylistUri);
    _idle = TextEditingController(text: '${c.idleSeconds}');
    _nightDim = TextEditingController(text: '${c.nightDimHour}');
    _morning = TextEditingController(text: '${c.morningHour}');
    _blackoutEnabled = c.blackoutEnabled;
    _blackoutStart = TextEditingController(
      text:
          '${c.blackoutStartHour.toString().padLeft(2, '0')}:${c.blackoutStartMinute.toString().padLeft(2, '0')}',
    );
    _blackoutEnd = TextEditingController(
      text:
          '${c.blackoutEndHour.toString().padLeft(2, '0')}:${c.blackoutEndMinute.toString().padLeft(2, '0')}',
    );
    _blackoutPeek = TextEditingController(text: '${c.blackoutPeekSeconds}');
    _homeLabel = TextEditingController(text: c.homeLabel);
    _homeAddress = TextEditingController(text: c.homeAddress);
    _schoolAddress = TextEditingController(text: c.schoolAddress);
    _workAddress = TextEditingController(text: c.workAddress);
    _schoolStart = TextEditingController(text: c.schoolStartAt);
    _workStart = TextEditingController(text: c.workStartAt);
    _commuteMargin = TextEditingController(text: '${c.commuteMarginMinutes}');
    _briefEnd = TextEditingController(text: '${c.briefMorningEndHour}');
    _partyUrl = TextEditingController(text: c.partyListUrl);
    _dataRefresh = TextEditingController(text: '${c.dataRefreshMinutes}');
    _deviceSync = TextEditingController(text: '${c.deviceSyncMinutes}');
    _climateRefresh =
        TextEditingController(text: '${c.climateRefreshMinutes}');
    _musicPoll = TextEditingController(text: '${c.musicPollSeconds}');
    _nightBright = TextEditingController(
      text: (c.nightDimBrightness * 100).round().toString(),
    );
    _dndBright = TextEditingController(
      text: (c.dndBrightness * 100).round().toString(),
    );
    _dayBright = TextEditingController(
      text: (c.dayBrightness * 100).round().toString(),
    );
    _showDayStrip = c.showDayStrip;
    _showMusic = c.showMusic;
    _showWeather = c.showWeather;
    _showCalendar = c.showCalendar;
    _showClimate = c.showClimate;
    _showHome = c.showHome;
    _showParty = c.showParty;
    _showLsMatches = c.showLsMatches;
    _showClockSeconds = c.showClockSeconds;
    _briefEnabled = c.briefEnabled;
    _autoShowMorningBrief = c.autoShowMorningBrief;
    _restShowClimate = c.restShowClimate;
    _restShowWeather = c.restShowWeather;
    _restShowNextEvent = c.restShowNextEvent;
    _frameoShuffle = c.frameoShuffle;
    _frameoShowClock = c.frameoShowClock;
    _restMode = c.restMode == 'classic' ? 'classic' : 'frameo';
    _frameoSlide = TextEditingController(text: '${c.frameoSlideSeconds}');
    _frameoFade = TextEditingController(text: '${c.frameoCrossfadeMs}');
    _vacationMode = c.vacationMode;
    _presenceMode = c.presenceMode;
    _weekdayPlan = List<String>.from(
      c.weekdayPlan.length == 7 ? c.weekdayPlan : AppConfig.defaultWeekdayPlan,
    );
    _calendars = c.effectiveCalendars
        .map(
          (cal) => _CalDraft(
            id: cal.id,
            name: TextEditingController(text: cal.name),
            label: cal.label,
            url: TextEditingController(text: cal.url),
          ),
        )
        .toList();
    if (_calendars.isEmpty) {
      _calendars = [
        _CalDraft(
          id: 'perso',
          name: TextEditingController(text: 'Perso'),
          label: 'perso',
          url: TextEditingController(),
        ),
      ];
    }
    _attachAutoSaveListeners();
    _listenersReady = true;
    unawaited(_loadWifi());
  }

  void _attachAutoSaveListeners() {
    final controllers = <TextEditingController>[
      _lat,
      _lon,
      _timezone,
      _nest,
      _playlist,
      _idle,
      _nightDim,
      _morning,
      _blackoutStart,
      _blackoutEnd,
      _blackoutPeek,
      _homeLabel,
      _homeAddress,
      _schoolAddress,
      _workAddress,
      _schoolStart,
      _workStart,
      _commuteMargin,
      _briefEnd,
      _partyUrl,
      _dataRefresh,
      _deviceSync,
      _climateRefresh,
      _musicPoll,
      _nightBright,
      _dndBright,
      _dayBright,
      _frameoSlide,
      _frameoFade,
      for (final cal in _calendars) ...[cal.name, cal.url],
    ];
    for (final c in controllers) {
      c.addListener(_scheduleSave);
    }
  }

  void _scheduleSave() {
    if (!_listenersReady) return;
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 650), () {
      unawaited(_saveAll(silent: true));
    });
  }

  @override
  void dispose() {
    _saveDebounce?.cancel();
    _lat.dispose();
    _lon.dispose();
    _timezone.dispose();
    _password.dispose();
    _nest.dispose();
    _playlist.dispose();
    _idle.dispose();
    _nightDim.dispose();
    _morning.dispose();
    _blackoutStart.dispose();
    _blackoutEnd.dispose();
    _blackoutPeek.dispose();
    _homeLabel.dispose();
    _homeAddress.dispose();
    _schoolAddress.dispose();
    _workAddress.dispose();
    _schoolStart.dispose();
    _workStart.dispose();
    _commuteMargin.dispose();
    _briefEnd.dispose();
    _partyUrl.dispose();
    _dataRefresh.dispose();
    _deviceSync.dispose();
    _climateRefresh.dispose();
    _musicPoll.dispose();
    _nightBright.dispose();
    _dndBright.dispose();
    _dayBright.dispose();
    _frameoSlide.dispose();
    _frameoFade.dispose();
    for (final cal in _calendars) {
      cal.dispose();
    }
    super.dispose();
  }

  Future<void> _loadWifi() async {
    try {
      final status = await _wifi.status();
      if (mounted) setState(() => _wifiStatus = status);
    } catch (e) {
      if (mounted) {
        setState(() {
          _message = '$e';
          _ok = false;
        });
      }
    }
  }

  Future<void> _scan() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final list = await _wifi.scan();
      if (!mounted) return;
      setState(() {
        _networks = list;
        _busy = false;
        _message = list.isEmpty ? 'Aucun réseau trouvé' : null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = '$e';
        _ok = false;
      });
    }
  }

  Future<void> _connect() async {
    final ssid = _selectedSsid;
    if (ssid == null || ssid.isEmpty) {
      setState(() {
        _message = 'Choisis un réseau';
        _ok = false;
      });
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final status = await _wifi.connect(
        ssid: ssid,
        password: _password.text,
        country: 'CH',
      );
      if (!mounted) return;
      setState(() {
        _wifiStatus = status;
        _busy = false;
        _ok = true;
        _message = status['message']?.toString() ?? 'Connecté';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _ok = false;
        _message = '$e'.replaceFirst('Bad state: ', '');
      });
    }
  }

  Future<void> _saveAll({bool bercher = false, bool silent = false}) async {
    final lat = bercher
        ? bercherLat
        : double.tryParse(_lat.text.replaceAll(',', '.'));
    final lon = bercher
        ? bercherLon
        : double.tryParse(_lon.text.replaceAll(',', '.'));
    if (lat == null || lon == null) {
      if (!silent) {
        setState(() {
          _message = 'Latitude / longitude invalides';
          _ok = false;
          _tab = _SettingsTab.place;
        });
      }
      return;
    }
    if (bercher) {
      _lat.text = bercherLat.toStringAsFixed(4);
      _lon.text = bercherLon.toStringAsFixed(4);
    }

    final idle = int.tryParse(_idle.text.trim()) ?? 60;
    final nightDim = int.tryParse(_nightDim.text.trim()) ?? 21;
    final morning = int.tryParse(_morning.text.trim()) ?? 7;
    final start = _parseHm(_blackoutStart.text, 23, 0);
    final end = _parseHm(_blackoutEnd.text, 7, 0);
    final peek = int.tryParse(_blackoutPeek.text.trim()) ?? 12;
    final margin = int.tryParse(_commuteMargin.text.trim()) ?? 10;
    final briefEnd = int.tryParse(_briefEnd.text.trim()) ?? 11;
    final dataRefresh = int.tryParse(_dataRefresh.text.trim()) ?? 2;
    final deviceSync = int.tryParse(_deviceSync.text.trim()) ?? 2;
    final climateRefresh = int.tryParse(_climateRefresh.text.trim()) ?? 10;
    final musicPoll = int.tryParse(_musicPoll.text.trim()) ?? 4;
    final nightBright =
        ((int.tryParse(_nightBright.text.trim()) ?? 45) / 100).clamp(0.05, 1.0);
    final dndBright =
        ((int.tryParse(_dndBright.text.trim()) ?? 18) / 100).clamp(0.05, 1.0);
    final dayBright =
        ((int.tryParse(_dayBright.text.trim()) ?? 100) / 100).clamp(0.05, 1.0);

    final calendars = _calendars
        .map(
          (c) => CalendarSource(
            id: c.id,
            name: c.name.text.trim().isEmpty ? 'Agenda' : c.name.text.trim(),
            label: c.label,
            url: c.url.text.trim(),
          ),
        )
        .toList();

    if (!silent) {
      setState(() {
        _busy = true;
        _message = null;
      });
    } else {
      _autoSaving = true;
    }
    try {
      await widget.controller.replace(
        widget.controller.config.copyWith(
          latitude: lat,
          longitude: lon,
          timezone: _timezone.text.trim().isEmpty
              ? 'Europe/Zurich'
              : _timezone.text.trim(),
          nestDeviceName: _nest.text.trim().isEmpty
              ? 'Salon Benjamin'
              : _nest.text.trim(),
          spotifyPlaylistUri: _playlist.text.trim(),
          idleSeconds: idle.clamp(15, 3600),
          nightDimHour: nightDim.clamp(0, 23),
          morningHour: morning.clamp(0, 23),
          blackoutEnabled: _blackoutEnabled,
          blackoutStartHour: start.$1,
          blackoutStartMinute: start.$2,
          blackoutEndHour: end.$1,
          blackoutEndMinute: end.$2,
          blackoutPeekSeconds: peek.clamp(3, 120),
          homeLabel: _homeLabel.text.trim().isEmpty
              ? 'Bercher'
              : _homeLabel.text.trim(),
          homeAddress: _homeAddress.text.trim().isEmpty
              ? 'Bercher, Switzerland'
              : _homeAddress.text.trim(),
          schoolAddress: _schoolAddress.text.trim(),
          workAddress: _workAddress.text.trim(),
          schoolStartAt: _schoolStart.text.trim().isEmpty
              ? '08:00'
              : _schoolStart.text.trim(),
          workStartAt: _workStart.text.trim().isEmpty
              ? '09:00'
              : _workStart.text.trim(),
          weekdayPlan: List<String>.from(_weekdayPlan),
          vacationMode: _vacationMode,
          commuteMarginMinutes: margin.clamp(0, 60),
          briefMorningEndHour: briefEnd.clamp(6, 14),
          partyListUrl: _partyUrl.text.trim(),
          calendars: calendars,
          presenceMode: _presenceMode,
          showDayStrip: _showDayStrip,
          showMusic: _showMusic,
          showWeather: _showWeather,
          showCalendar: _showCalendar,
          showClimate: _showClimate,
          showHome: _showHome,
          showParty: _showParty,
          showLsMatches: _showLsMatches,
          showClockSeconds: _showClockSeconds,
          briefEnabled: _briefEnabled,
          autoShowMorningBrief: _autoShowMorningBrief,
          restShowClimate: _restShowClimate,
          restShowWeather: _restShowWeather,
          restShowNextEvent: _restShowNextEvent,
          restMode: _restMode,
          frameoSlideSeconds:
              (int.tryParse(_frameoSlide.text.trim()) ?? 10).clamp(3, 120),
          frameoCrossfadeMs:
              (int.tryParse(_frameoFade.text.trim()) ?? 900).clamp(200, 3000),
          frameoShuffle: _frameoShuffle,
          frameoShowClock: _frameoShowClock,
          nightDimBrightness: nightBright,
          dndBrightness: dndBright,
          dayBrightness: dayBright,
          dataRefreshMinutes: dataRefresh.clamp(1, 60),
          deviceSyncMinutes: deviceSync.clamp(1, 30),
          climateRefreshMinutes: climateRefresh.clamp(1, 60),
          musicPollSeconds: musicPoll.clamp(2, 60),
        ),
      );
      if (!mounted) return;
      setState(() {
        _busy = false;
        _autoSaving = false;
        _ok = true;
        _message = bercher
            ? 'Enregistré — météo Bercher'
            : (silent ? 'Enregistré' : 'Tous les paramètres enregistrés');
      });
      widget.onSaved();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _autoSaving = false;
        _ok = false;
        _message = '$e';
      });
    }
  }

  (int, int) _parseHm(String raw, int fallbackH, int fallbackM) {
    final parts = raw.trim().split(':');
    if (parts.length < 2) return (fallbackH, fallbackM);
    final h = int.tryParse(parts[0]) ?? fallbackH;
    final m = int.tryParse(parts[1]) ?? fallbackM;
    return (h.clamp(0, 23), m.clamp(0, 59));
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black54,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860, maxHeight: 680),
          child: Material(
            color: SalonTheme.bgElevated,
            borderRadius: BorderRadius.circular(26),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                border: Border.all(
                  color: SalonTheme.sand.withValues(alpha: 0.16),
                ),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    SalonTheme.bgSoft.withValues(alpha: 0.95),
                    SalonTheme.bgElevated,
                    SalonTheme.bgMid,
                  ],
                ),
              ),
              child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Paramètres',
                          style: TextStyle(
                            fontFamily: SalonTheme.displayFont,
                            color: SalonTheme.text,
                            fontSize: 24,
                            fontWeight: FontWeight.w300,
                            letterSpacing: -0.4,
                          ),
                        ),
                      ),
                      Text(
                        _ok
                            ? (_message ?? 'Enregistré')
                            : 'Enregistrement auto',
                        style: TextStyle(
                          color: _ok
                              ? SalonTheme.sand
                              : SalonTheme.muted,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton(
                        onPressed: widget.onClose,
                        icon: const Icon(Icons.close, color: SalonTheme.muted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 40,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        for (final tab in _SettingsTab.values)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(_tabLabel(tab)),
                              selected: _tab == tab,
                              onSelected: (_) => setState(() => _tab = tab),
                              selectedColor: SalonTheme.sand.withValues(
                                alpha: 0.28,
                              ),
                              labelStyle: TextStyle(
                                color: _tab == tab
                                    ? SalonTheme.sand
                                    : SalonTheme.muted,
                                fontWeight: FontWeight.w600,
                              ),
                              backgroundColor: SalonTheme.bgMid,
                              side: BorderSide(
                                color: _tab == tab
                                    ? SalonTheme.sandDim
                                    : SalonTheme.lineSoft,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: ListView(
                      children: [
                        ..._buildTabBody(),
                        if (_message != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            _message!,
                            style: TextStyle(
                              color: _ok
                                  ? SalonTheme.on
                                  : SalonTheme.danger,
                              fontSize: 13,
                            ),
                          ),
                        ],
                        if (_busy) ...[
                          const SizedBox(height: 12),
                          const Center(
                            child: SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: SalonTheme.sand,
                              ),
                            ),
                          ),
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

  String _tabLabel(_SettingsTab tab) {
    switch (tab) {
      case _SettingsTab.display:
        return 'Affichage';
      case _SettingsTab.screen:
        return 'Écran';
      case _SettingsTab.place:
        return 'Lieu';
      case _SettingsTab.brief:
        return 'Brief';
      case _SettingsTab.calendars:
        return 'Agendas';
      case _SettingsTab.music:
        return 'Musique';
      case _SettingsTab.more:
        return 'Plus';
      case _SettingsTab.wifi:
        return 'Wi‑Fi';
    }
  }

  List<Widget> _buildTabBody() {
    switch (_tab) {
      case _SettingsTab.display:
        return _displayTab();
      case _SettingsTab.screen:
        return _screenTab();
      case _SettingsTab.place:
        return _placeTab();
      case _SettingsTab.brief:
        return _briefTab();
      case _SettingsTab.calendars:
        return _calendarsTab();
      case _SettingsTab.music:
        return _musicTab();
      case _SettingsTab.more:
        return _moreTab();
      case _SettingsTab.wifi:
        return _wifiTab();
    }
  }

  List<Widget> _displayTab() {
    return [
      _section('Blocs du tableau'),
      _hint('Masque ou affiche chaque zone du mur.'),
      _toggle('Bandeau du jour', _showDayStrip, (v) => _showDayStrip = v),
      _toggle('Barre musique', _showMusic, (v) => _showMusic = v),
      _toggle('Météo', _showWeather, (v) => _showWeather = v),
      _toggle('Calendrier', _showCalendar, (v) => _showCalendar = v),
      _toggle('Climat salon', _showClimate, (v) => _showClimate = v),
      _toggle('Maison / scènes', _showHome, (v) => _showHome = v),
      _toggle('Compteur fête', _showParty, (v) => _showParty = v),
      _toggle('Matchs Lausanne-Sport', _showLsMatches, (v) => _showLsMatches = v),
      _toggle('Secondes sur l’horloge', _showClockSeconds, (v) {
        _showClockSeconds = v;
      }),
      const SizedBox(height: 14),
      _section('Mode repos'),
      _toggle('Climat en veille', _restShowClimate, (v) => _restShowClimate = v),
      _toggle('Météo en veille', _restShowWeather, (v) => _restShowWeather = v),
      _toggle('Prochain RDV en veille', _restShowNextEvent, (v) {
        _restShowNextEvent = v;
      }),
      const SizedBox(height: 14),
      _section('Mode veille'),
      _hint('Frameo = photos. Classique = horloge, match, agenda.'),
      SegmentedButton<String>(
        segments: const [
          ButtonSegment(value: 'frameo', label: Text('Frameo')),
          ButtonSegment(value: 'classic', label: Text('Classique')),
        ],
        selected: {_restMode},
        onSelectionChanged: (s) {
          setState(() => _restMode = s.first);
          _scheduleSave();
        },
      ),
      if (_restMode == 'frameo') ...[
        const SizedBox(height: 12),
        _section('Frameo'),
        TextField(
          controller: _frameoSlide,
          keyboardType: TextInputType.number,
          style: const TextStyle(color: SalonTheme.text),
          decoration: _fieldDeco('Temps entre photos (sec)'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _frameoFade,
          keyboardType: TextInputType.number,
          style: const TextStyle(color: SalonTheme.text),
          decoration: _fieldDeco('Fondue (ms)'),
        ),
        _toggle('Ordre aléatoire', _frameoShuffle, (v) => _frameoShuffle = v),
        _toggle('Heure + météo', _frameoShowClock, (v) => _frameoShowClock = v),
      ],
    ];
  }

  List<Widget> _screenTab() {
    return [
      _section('Repos & luminosité'),
      _hint('Délai d’inactivité, plages nuit / matin, niveaux de backlight.'),
      TextField(
        controller: _idle,
        keyboardType: TextInputType.number,
        style: const TextStyle(color: SalonTheme.text),
        decoration: _fieldDeco('Repos au repos (sec)'),
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: _nightDim,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: SalonTheme.text),
              decoration: _fieldDeco('Heure nuit (0–23)'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _morning,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: SalonTheme.text),
              decoration: _fieldDeco('Heure matin (0–23)'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: _nightBright,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: SalonTheme.text),
              decoration: _fieldDeco('Luminosité nuit %'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _dndBright,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: SalonTheme.text),
              decoration: _fieldDeco('Luminosité DND %'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _dayBright,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: SalonTheme.text),
              decoration: _fieldDeco('Luminosité jour %'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 16),
      _section('Extinction totale'),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text(
          'Blackout (créneau)',
          style: TextStyle(color: SalonTheme.text),
        ),
        value: _blackoutEnabled,
        activeThumbColor: SalonTheme.sand,
        onChanged: (v) {
          setState(() => _blackoutEnabled = v);
          _scheduleSave();
        },
      ),
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: _blackoutStart,
              style: const TextStyle(color: SalonTheme.text),
              decoration: _fieldDeco('Début HH:MM'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _blackoutEnd,
              style: const TextStyle(color: SalonTheme.text),
              decoration: _fieldDeco('Fin HH:MM'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _blackoutPeek,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: SalonTheme.text),
              decoration: _fieldDeco('Peek (sec)'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 16),
      _section('Rafraîchissement'),
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: _dataRefresh,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: SalonTheme.text),
              decoration: _fieldDeco('Données (min)'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _deviceSync,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: SalonTheme.text),
              decoration: _fieldDeco('Appareils (min)'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: _climateRefresh,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: SalonTheme.text),
              decoration: _fieldDeco('Température salon (min)'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _musicPoll,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: SalonTheme.text),
              decoration: _fieldDeco('Musique (sec)'),
            ),
          ),
        ],
      ),
    ];
  }

  List<Widget> _placeTab() {
    return [
      _section('Météo & fuseau'),
      Text(
        'Actuellement : ${_lat.text}, ${_lon.text} '
        '(${_isBercher() ? 'Bercher' : 'personnalisé'})',
        style: const TextStyle(color: SalonTheme.muted, fontSize: 13),
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: _lat,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              style: const TextStyle(color: SalonTheme.text),
              decoration: _fieldDeco('Latitude'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _lon,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              style: const TextStyle(color: SalonTheme.text),
              decoration: _fieldDeco('Longitude'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _timezone,
        style: const TextStyle(color: SalonTheme.text),
        decoration: _fieldDeco('Fuseau (ex. Europe/Zurich)'),
      ),
      const SizedBox(height: 10),
      OutlinedButton(
        onPressed: _busy ? null : () => _saveAll(bercher: true, silent: false),
        style: OutlinedButton.styleFrom(
          foregroundColor: SalonTheme.sand,
          side: const BorderSide(color: SalonTheme.sandDim),
        ),
        child: const Text('Utiliser Bercher (VD)'),
      ),
    ];
  }

  List<Widget> _briefTab() {
    return [
      _section('Brief matin'),
      _toggle('Activer le brief', _briefEnabled, (v) => _briefEnabled = v),
      _toggle(
        'Afficher au réveil auto',
        _autoShowMorningBrief,
        (v) => _autoShowMorningBrief = v,
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: _homeLabel,
              style: const TextStyle(color: SalonTheme.text),
              decoration: _fieldDeco('Nom maison'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _homeAddress,
              style: const TextStyle(color: SalonTheme.text),
              decoration: _fieldDeco('Adresse départ'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _schoolAddress,
        style: const TextStyle(color: SalonTheme.text),
        decoration: _fieldDeco('Adresse école'),
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _workAddress,
        style: const TextStyle(color: SalonTheme.text),
        decoration: _fieldDeco('Adresse travail'),
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: _schoolStart,
              style: const TextStyle(color: SalonTheme.text),
              decoration: _fieldDeco('Début école HH:MM'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _workStart,
              style: const TextStyle(color: SalonTheme.text),
              decoration: _fieldDeco('Début travail HH:MM'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: _commuteMargin,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: SalonTheme.text),
              decoration: _fieldDeco('Marge trajet (min)'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _briefEnd,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: SalonTheme.text),
              decoration: _fieldDeco('Brief jusqu’à (h)'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 16),
      _section('Planning semaine'),
      _toggle(
        'Mode vacances',
        _vacationMode,
        (v) => _vacationMode = v,
      ),
      _hint(
        _vacationMode
            ? 'Activé : l’écran de veille affiche « En vacances ».'
            : 'École · Travail · Off (sinon mode vacances ci-dessus).',
      ),
      for (var i = 0; i < 7; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              SizedBox(
                width: 44,
                child: Text(
                  _dayLabels[i],
                  style: const TextStyle(color: SalonTheme.muted),
                ),
              ),
              Expanded(
                child: SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'ecole', label: Text('École')),
                    ButtonSegment(value: 'travail', label: Text('Travail')),
                    ButtonSegment(value: 'off', label: Text('Off')),
                  ],
                  selected: {_weekdayPlan[i]},
                  onSelectionChanged: (s) {
                    setState(() => _weekdayPlan[i] = s.first);
                    _scheduleSave();
                  },
                  style: ButtonStyle(
                    foregroundColor: WidgetStateProperty.resolveWith((states) {
                      return states.contains(WidgetState.selected)
                          ? SalonTheme.bg
                          : SalonTheme.text;
                    }),
                    backgroundColor: WidgetStateProperty.resolveWith((states) {
                      return states.contains(WidgetState.selected)
                          ? SalonTheme.sand
                          : const Color(0xFF1B202B);
                    }),
                  ),
                ),
              ),
            ],
          ),
        ),
    ];
  }

  List<Widget> _calendarsTab() {
    return [
      _section('Agendas iCal'),
      _hint('URL secrète Google Calendar (webcal → https).'),
      for (var i = 0; i < _calendars.length; i++) ...[
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF1B202B),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: SalonTheme.line),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _calendars[i].name,
                      style: const TextStyle(color: SalonTheme.text),
                      decoration: _fieldDeco('Nom'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  DropdownButton<String>(
                    value: _calendars[i].label,
                    dropdownColor: const Color(0xFF1B202B),
                    style: const TextStyle(color: SalonTheme.text),
                    items: const [
                      DropdownMenuItem(value: 'perso', child: Text('perso')),
                      DropdownMenuItem(
                        value: 'famille',
                        child: Text('famille'),
                      ),
                      DropdownMenuItem(
                        value: 'travail',
                        child: Text('travail'),
                      ),
                      DropdownMenuItem(value: 'autre', child: Text('autre')),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() => _calendars[i].label = v);
                      _scheduleSave();
                    },
                  ),
                  IconButton(
                    onPressed: _calendars.length <= 1
                        ? null
                        : () {
                            setState(() {
                              _calendars[i].dispose();
                              _calendars.removeAt(i);
                            });
                            _scheduleSave();
                          },
                    icon: const Icon(Icons.delete_outline,
                        color: SalonTheme.danger),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _calendars[i].url,
                style: const TextStyle(color: SalonTheme.text),
                decoration: _fieldDeco('URL iCal'),
              ),
            ],
          ),
        ),
      ],
      OutlinedButton.icon(
        onPressed: () {
          final draft = _CalDraft(
            id: 'cal${_calendars.length + 1}',
            name: TextEditingController(text: 'Agenda'),
            label: 'perso',
            url: TextEditingController(),
          );
          draft.name.addListener(_scheduleSave);
          draft.url.addListener(_scheduleSave);
          setState(() => _calendars.add(draft));
          _scheduleSave();
        },
        icon: const Icon(Icons.add, size: 18),
        label: const Text('Ajouter un agenda'),
        style: OutlinedButton.styleFrom(
          foregroundColor: SalonTheme.text,
          side: const BorderSide(color: SalonTheme.line),
        ),
      ),
    ];
  }

  List<Widget> _musicTab() {
    return [
      _section('Spotify / Nest'),
      _hint(
        'OAuth Spotify via :8080 (reconnecte une fois pour les playlists). '
        'Ici : Nest + playlist défaut.',
      ),
      TextField(
        controller: _nest,
        style: const TextStyle(color: SalonTheme.text),
        decoration: _fieldDeco('Nom Nest (Spotify Connect)'),
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _playlist,
        style: const TextStyle(color: SalonTheme.text),
        decoration: _fieldDeco('Playlist URI (spotify:playlist:…)'),
      ),
    ];
  }

  List<Widget> _moreTab() {
    return [
      _section('Version'),
      _hint(
        'v${AppVersion.label}'
        '${AppVersion.builtAt != null ? ' · build ${AppVersion.builtAt}' : ''}'
        ' — MAJ sans reflash : admin :8080 → Mise à jour, ou push-pi.ps1',
      ),
      const SizedBox(height: 12),
      _section('Présence téléphone'),
      _hint('live = GPS réel · fake = lieu fictif · disabled = masqué'),
      SegmentedButton<String>(
        segments: const [
          ButtonSegment(value: 'live', label: Text('Live')),
          ButtonSegment(value: 'fake', label: Text('Fake')),
          ButtonSegment(value: 'disabled', label: Text('Off')),
        ],
        selected: {_presenceMode},
        onSelectionChanged: (s) {
          setState(() => _presenceMode = s.first);
          _scheduleSave();
        },
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.selected)
                ? SalonTheme.bg
                : SalonTheme.text;
          }),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.selected)
                ? SalonTheme.sand
                : const Color(0xFF1B202B);
          }),
        ),
      ),
      const SizedBox(height: 18),
      _section('Fête / Zonko'),
      TextField(
        controller: _partyUrl,
        style: const TextStyle(color: SalonTheme.text),
        decoration: _fieldDeco('Lien liste publique Zonko'),
      ),
    ];
  }

  List<Widget> _wifiTab() {
    final wifi = _wifiStatus;
    return [
      _section('Wi‑Fi'),
      Text(
        wifi == null ? 'Chargement…' : (wifi['message']?.toString() ?? ''),
        style: const TextStyle(color: SalonTheme.muted, fontSize: 13),
      ),
      if (wifi?['ip'] != null)
        Text(
          'IP ${wifi!['ip']}  ·  Admin http://${wifi['ip']}:8080',
          style: const TextStyle(color: SalonTheme.sandDim, fontSize: 12),
        ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _busy ? null : _scan,
              icon: const Icon(Icons.wifi_find, size: 18),
              label: const Text('Scanner'),
              style: OutlinedButton.styleFrom(
                foregroundColor: SalonTheme.text,
                side: const BorderSide(color: SalonTheme.line),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton(
              onPressed: _busy ? null : _connect,
              style: FilledButton.styleFrom(
                backgroundColor: SalonTheme.on,
                foregroundColor: SalonTheme.bg,
              ),
              child: const Text('Connecter'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _password,
        obscureText: true,
        style: const TextStyle(color: SalonTheme.text),
        decoration: _fieldDeco('Mot de passe Wi‑Fi'),
      ),
      const SizedBox(height: 10),
      ..._networks.take(8).map((n) {
        final ssid = n['ssid']?.toString() ?? '';
        final selected = ssid == _selectedSsid;
        return Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Material(
            color: selected
                ? const Color(0xFF243326)
                : const Color(0xFF1B202B),
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              onTap: () => setState(() => _selectedSsid = ssid),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.wifi,
                      size: 18,
                      color: selected ? SalonTheme.on : SalonTheme.muted,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        ssid,
                        style: const TextStyle(color: SalonTheme.text),
                      ),
                    ),
                    Text(
                      '${n['signal']}%',
                      style: const TextStyle(
                        color: SalonTheme.muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }),
    ];
  }

  Widget _section(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        title,
        style: const TextStyle(
          color: SalonTheme.sand,
          fontWeight: FontWeight.w600,
          fontSize: 16,
        ),
      ),
    );
  }

  Widget _hint(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(color: SalonTheme.muted, fontSize: 12),
      ),
    );
  }

  Widget _toggle(String title, bool value, ValueChanged<bool> onChanged) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title, style: const TextStyle(color: SalonTheme.text)),
      value: value,
      activeThumbColor: SalonTheme.sand,
      onChanged: (v) {
        setState(() => onChanged(v));
        _scheduleSave();
      },
    );
  }

  bool _isBercher() {
    final lat = double.tryParse(_lat.text.replaceAll(',', '.'));
    final lon = double.tryParse(_lon.text.replaceAll(',', '.'));
    if (lat == null || lon == null) return false;
    return (lat - bercherLat).abs() < 0.02 && (lon - bercherLon).abs() < 0.02;
  }

  InputDecoration _fieldDeco(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: SalonTheme.muted),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: SalonTheme.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: SalonTheme.sandDim),
      ),
    );
  }
}

class _CalDraft {
  _CalDraft({
    required this.id,
    required this.name,
    required this.label,
    required this.url,
  });

  final String id;
  final TextEditingController name;
  String label;
  final TextEditingController url;

  void dispose() {
    name.dispose();
    url.dispose();
  }
}
