class AppConfig {
  const AppConfig({
    required this.latitude,
    required this.longitude,
    required this.timezone,
    required this.calendars,
    required this.idleSeconds,
    required this.nightDimHour,
    required this.morningHour,
    required this.devices,
    this.tuya = const TuyaConfig(),
    this.calendarIcalUrl = '',
    this.partyListUrl = '',
    this.nestDeviceName = 'Salon Benjamin',
    this.spotifyClientId = '',
    this.spotifyClientSecret = '',
    this.spotifyRefreshToken = '',
    this.spotifyNestDeviceId = '',
    this.spotifyPlaylistUri = '',
    this.spotifyVisiblePlaylistIds = const [],
    this.spotifyShowLiked = true,
    this.blackoutEnabled = false,
    this.blackoutStartHour = 23,
    this.blackoutStartMinute = 0,
    this.blackoutEndHour = 7,
    this.blackoutEndMinute = 0,
    this.presencePlace = '',
    this.presenceUpdatedAt = '',
    this.presenceMode = 'live',
    this.schoolAddress = 'Rue de Genève 63, 1004 Lausanne',
    this.workAddress = 'Avenue des Bergières 42, 1004 Lausanne',
    this.homeLabel = 'Bercher',
    this.homeAddress = 'Bercher, Switzerland',
    this.schoolStartAt = '08:00',
    this.workStartAt = '09:00',
    this.weekdayPlan = const [
      'ecole',
      'ecole',
      'ecole',
      'travail',
      'travail',
      'off',
      'off',
    ],
    this.vacationMode = false,
    this.commuteMarginMinutes = 10,
    this.briefMorningEndHour = 11,
    this.showDayStrip = true,
    this.showMusic = true,
    this.showWeather = true,
    this.showCalendar = true,
    this.showClimate = true,
    this.showHome = true,
    this.showParty = true,
    this.showLsMatches = true,
    this.showClockSeconds = true,
    this.briefEnabled = true,
    this.autoShowMorningBrief = true,
    this.restShowClimate = true,
    this.restShowWeather = true,
    this.restShowNextEvent = true,
    this.restMode = 'frameo',
    this.frameoSlideSeconds = 10,
    this.frameoShuffle = false,
    this.frameoShowClock = true,
    this.frameoCrossfadeMs = 900,
    this.nightDimBrightness = 0.45,
    this.dndBrightness = 0.18,
    this.dayBrightness = 1.0,
    this.dataRefreshMinutes = 2,
    this.deviceSyncMinutes = 2,
    this.climateRefreshMinutes = 10,
    this.musicPollSeconds = 4,
    this.blackoutPeekSeconds = 12,
    this.adguardMonitorEnabled = true,
    this.adguardHost = '192.168.0.40',
    this.adguardHttpPort = 3000,
    this.adguardSecondaryHost = '192.168.0.17',
    this.adguardSecondaryHttpPort = 80,
    this.adguardUsername = '',
    this.adguardPassword = '',
    this.adguardCheckSeconds = 15,
    this.alertEmail = '',
    this.smtpHost = '',
    this.smtpPort = 587,
    this.smtpUser = '',
    this.smtpPassword = '',
    this.smtpFrom = '',
    this.emailOnAdguardDown = true,
    this.emailOnProtectionOff = true,
  });

  final double latitude;
  final double longitude;
  final String timezone;
  final List<CalendarSource> calendars;
  final int idleSeconds;
  final int nightDimHour;
  final int morningHour;
  final List<DeviceConfig> devices;
  final TuyaConfig tuya;

  /// Ancien champ — gardé pour compat lecture.
  final String calendarIcalUrl;

  /// Lien Zonko public, ex. https://events.zonko.ch/liste/...
  final String partyListUrl;

  /// Nom Spotify Connect / Nest (ex. « Salon Benjamin »).
  final String nestDeviceName;

  final String spotifyClientId;
  final String spotifyClientSecret;
  final String spotifyRefreshToken;

  /// Dernier id Spotify Connect du Nest (mémorisé quand il est visible).
  final String spotifyNestDeviceId;

  /// Ex. spotify:playlist:37i9dQZF1DXcBWIGoYBM5M
  final String spotifyPlaylistUri;

  /// Playlists affichées sur le mural (ids). Vide = toutes.
  final List<String> spotifyVisiblePlaylistIds;

  /// Afficher « Titres likés » sur la page Musique.
  final bool spotifyShowLiked;

  /// Écran totalement éteint (backlight off) entre start et end.
  final bool blackoutEnabled;
  final int blackoutStartHour;
  final int blackoutStartMinute;
  final int blackoutEndHour;
  final int blackoutEndMinute;

  /// Dernier village / lieu envoyé par le téléphone (« Où je suis »).
  final String presencePlace;
  final String presenceUpdatedAt;

  /// live | disabled | fake
  final String presenceMode;

  /// Destinations brief matin (n8n / fallback local).
  final String schoolAddress;
  final String workAddress;
  final String homeLabel;

  /// Adresse de départ pour le trajet (OSRM / Nominatim).
  final String homeAddress;

  /// Heure de début typique (HH:mm) selon le contexte du jour.
  final String schoolStartAt;
  final String workStartAt;

  /// Planning lun→dim : `ecole` | `travail` | `off` (config manuelle).
  final List<String> weekdayPlan;

  /// Force le contexte « vacances » (ignore le planning semaine).
  final bool vacationMode;

  final int commuteMarginMinutes;

  /// Fin de la fenêtre « montrer le brief au réveil » (ex. 11h).
  final int briefMorningEndHour;

  /// Visibilité des blocs du tableau.
  final bool showDayStrip;
  final bool showMusic;
  final bool showWeather;
  final bool showCalendar;
  final bool showClimate;
  final bool showHome;
  final bool showParty;
  final bool showLsMatches;
  final bool showClockSeconds;

  /// Brief matin (n8n / fallback).
  final bool briefEnabled;
  final bool autoShowMorningBrief;

  /// Contenu affiché en mode repos.
  final bool restShowClimate;
  final bool restShowWeather;
  final bool restShowNextEvent;

  /// Veille : `frameo` (photos) | `classic` (cartes).
  final String restMode;

  /// Cadre Frameo (diaporama veille).
  final int frameoSlideSeconds;
  final bool frameoShuffle;
  final bool frameoShowClock;
  final int frameoCrossfadeMs;

  /// Luminosité auto (0.05–1.0).
  final double nightDimBrightness;
  final double dndBrightness;
  final double dayBrightness;

  /// Intervalles de rafraîchissement.
  final int dataRefreshMinutes;
  final int deviceSyncMinutes;

  /// Capteur température salon (indépendant des lampes / blackout).
  final int climateRefreshMinutes;
  final int musicPollSeconds;

  /// Durée du « peek » tactile pendant un blackout (sec).
  final int blackoutPeekSeconds;

  /// Alerte plein écran si AdGuard (primaire/secondaire) down / protection off.
  final bool adguardMonitorEnabled;
  final String adguardHost;
  final int adguardHttpPort;
  final String adguardSecondaryHost;
  final int adguardSecondaryHttpPort;
  final String adguardUsername;
  final String adguardPassword;
  final int adguardCheckSeconds;

  /// Alertes e-mail (SMTP).
  final String alertEmail;
  final String smtpHost;
  final int smtpPort;
  final String smtpUser;
  final String smtpPassword;
  final String smtpFrom;
  final bool emailOnAdguardDown;
  final bool emailOnProtectionOff;

  static const defaultWeekdayPlan = [
    'ecole',
    'ecole',
    'ecole',
    'travail',
    'travail',
    'off',
    'off',
  ];

  /// Contexte du jour selon [weekdayPlan] (1=lun … 7=dim), ou vacances.
  String contextForDate(DateTime date) {
    if (vacationMode) return 'vacances';
    final plan = weekdayPlan.length == 7
        ? weekdayPlan
        : defaultWeekdayPlan;
    final raw = plan[date.weekday - 1].trim().toLowerCase();
    if (raw == 'ecole' || raw == 'école') return 'ecole';
    if (raw == 'travail' || raw == 'work') return 'travail';
    return 'off';
  }

  String? destinationForContext(String context) {
    switch (context) {
      case 'ecole':
        return schoolAddress.trim().isEmpty ? null : schoolAddress.trim();
      case 'travail':
        return workAddress.trim().isEmpty ? null : workAddress.trim();
      default:
        return null;
    }
  }

  String? startAtForContext(String context) {
    switch (context) {
      case 'ecole':
        return schoolStartAt.trim().isEmpty ? null : schoolStartAt.trim();
      case 'travail':
        return workStartAt.trim().isEmpty ? null : workStartAt.trim();
      default:
        return null;
    }
  }

  bool get hasCalendars =>
      calendars.any((c) => c.url.trim().isNotEmpty) ||
      calendarIcalUrl.trim().isNotEmpty;

  /// true si [now] est dans la plage d'extinction (gère le passage minuit).
  bool isBlackoutActive(DateTime now) {
    if (!blackoutEnabled) return false;
    final mins = now.hour * 60 + now.minute;
    final start =
        blackoutStartHour.clamp(0, 23) * 60 + blackoutStartMinute.clamp(0, 59);
    final end =
        blackoutEndHour.clamp(0, 23) * 60 + blackoutEndMinute.clamp(0, 59);
    if (start == end) return false;
    if (start < end) return mins >= start && mins < end;
    return mins >= start || mins < end;
  }

  List<CalendarSource> get effectiveCalendars {
    if (calendars.isNotEmpty) return calendars;
    if (calendarIcalUrl.trim().isNotEmpty) {
      return [
        CalendarSource(
          id: 'principal',
          name: 'Agenda',
          label: 'perso',
          url: calendarIcalUrl.trim(),
        ),
      ];
    }
    return const [];
  }

  factory AppConfig.fromJson(Map<String, dynamic> json) {
    final devicesJson = json['devices'] as List<dynamic>? ?? const [];
    final calendarsJson = json['calendars'] as List<dynamic>? ?? const [];
    var calendars = calendarsJson
        .whereType<Map<String, dynamic>>()
        .map(CalendarSource.fromJson)
        .toList();
    final legacy = json['calendarIcalUrl'] as String? ?? '';
    if (calendars.isEmpty && legacy.trim().isNotEmpty) {
      calendars = [
        CalendarSource(
          id: 'principal',
          name: 'Agenda',
          label: 'perso',
          url: legacy.trim(),
        ),
      ];
    }
    return AppConfig(
      latitude: (json['latitude'] as num?)?.toDouble() ?? 46.6921,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 6.7085,
      timezone: json['timezone'] as String? ?? 'Europe/Zurich',
      calendars: calendars,
      calendarIcalUrl: legacy,
      idleSeconds: json['idleSeconds'] as int? ?? 60,
      nightDimHour: json['nightDimHour'] as int? ?? 21,
      morningHour: json['morningHour'] as int? ?? 7,
      devices: devicesJson
          .whereType<Map<String, dynamic>>()
          .map(DeviceConfig.fromJson)
          .toList(),
      tuya: TuyaConfig.fromJson(
        json['tuya'] as Map<String, dynamic>? ?? const {},
      ),
      partyListUrl: json['partyListUrl'] as String? ??
          'https://events.zonko.ch/liste/hEUiiY2ZfghasNezViXSwMgav4',
      nestDeviceName: json['nestDeviceName'] as String? ?? 'Salon Benjamin',
      spotifyClientId: json['spotifyClientId'] as String? ?? '',
      spotifyClientSecret: json['spotifyClientSecret'] as String? ?? '',
      spotifyRefreshToken: json['spotifyRefreshToken'] as String? ?? '',
      spotifyNestDeviceId: json['spotifyNestDeviceId'] as String? ?? '',
      spotifyPlaylistUri: json['spotifyPlaylistUri'] as String? ?? '',
      spotifyVisiblePlaylistIds: (json['spotifyVisiblePlaylistIds']
                  as List<dynamic>? ??
              const [])
          .map((e) => '$e'.trim())
          .where((e) => e.isNotEmpty)
          .toList(),
      spotifyShowLiked: json['spotifyShowLiked'] != false,
      blackoutEnabled: json['blackoutEnabled'] == true,
      blackoutStartHour: json['blackoutStartHour'] as int? ?? 23,
      blackoutStartMinute: json['blackoutStartMinute'] as int? ?? 0,
      blackoutEndHour: json['blackoutEndHour'] as int? ?? 7,
      blackoutEndMinute: json['blackoutEndMinute'] as int? ?? 0,
      presencePlace: json['presencePlace'] as String? ?? '',
      presenceUpdatedAt: json['presenceUpdatedAt'] as String? ?? '',
      presenceMode: json['presenceMode'] as String? ?? 'live',
      schoolAddress: json['schoolAddress'] as String? ??
          'Rue de Genève 63, 1004 Lausanne',
      workAddress: json['workAddress'] as String? ??
          'Avenue des Bergières 42, 1004 Lausanne',
      homeLabel: json['homeLabel'] as String? ?? 'Bercher',
      homeAddress: json['homeAddress'] as String? ?? 'Bercher, Switzerland',
      schoolStartAt: json['schoolStartAt'] as String? ?? '08:00',
      workStartAt: json['workStartAt'] as String? ?? '09:00',
      weekdayPlan: _parseWeekdayPlan(json['weekdayPlan']),
      vacationMode: json['vacationMode'] == true,
      commuteMarginMinutes: json['commuteMarginMinutes'] as int? ?? 10,
      briefMorningEndHour: json['briefMorningEndHour'] as int? ?? 11,
      showDayStrip: json['showDayStrip'] != false,
      showMusic: json['showMusic'] != false,
      showWeather: json['showWeather'] != false,
      showCalendar: json['showCalendar'] != false,
      showClimate: json['showClimate'] != false,
      showHome: json['showHome'] != false,
      showParty: json['showParty'] != false,
      showLsMatches: json['showLsMatches'] != false,
      showClockSeconds: json['showClockSeconds'] != false,
      briefEnabled: json['briefEnabled'] != false,
      autoShowMorningBrief: json['autoShowMorningBrief'] != false,
      restShowClimate: json['restShowClimate'] != false,
      restShowWeather: json['restShowWeather'] != false,
      restShowNextEvent: json['restShowNextEvent'] != false,
      restMode: () {
        final m = (json['restMode'] as String? ?? 'frameo').trim().toLowerCase();
        return m == 'classic' ? 'classic' : 'frameo';
      }(),
      frameoSlideSeconds:
          (json['frameoSlideSeconds'] as int? ?? 10).clamp(3, 120),
      frameoShuffle: json['frameoShuffle'] == true,
      frameoShowClock: json['frameoShowClock'] != false,
      frameoCrossfadeMs:
          (json['frameoCrossfadeMs'] as int? ?? 900).clamp(200, 3000),
      nightDimBrightness: _clampRatio(
        (json['nightDimBrightness'] as num?)?.toDouble() ?? 0.45,
      ),
      dndBrightness: _clampRatio(
        (json['dndBrightness'] as num?)?.toDouble() ?? 0.18,
      ),
      dayBrightness: _clampRatio(
        (json['dayBrightness'] as num?)?.toDouble() ?? 1.0,
      ),
      dataRefreshMinutes:
          (json['dataRefreshMinutes'] as int? ?? 2).clamp(1, 60),
      deviceSyncMinutes:
          (json['deviceSyncMinutes'] as int? ?? 2).clamp(1, 30),
      climateRefreshMinutes:
          (json['climateRefreshMinutes'] as int? ?? 10).clamp(1, 60),
      musicPollSeconds:
          (json['musicPollSeconds'] as int? ?? 4).clamp(2, 60),
      blackoutPeekSeconds:
          (json['blackoutPeekSeconds'] as int? ?? 12).clamp(3, 120),
      adguardMonitorEnabled: json['adguardMonitorEnabled'] != false,
      adguardHost: (json['adguardHost'] as String? ?? '192.168.0.40').trim(),
      adguardHttpPort:
          (json['adguardHttpPort'] as int? ?? 3000).clamp(1, 65535),
      adguardSecondaryHost:
          (json['adguardSecondaryHost'] as String? ?? '192.168.0.17').trim(),
      adguardSecondaryHttpPort:
          (json['adguardSecondaryHttpPort'] as int? ?? 80).clamp(1, 65535),
      adguardUsername: json['adguardUsername'] as String? ?? '',
      adguardPassword: json['adguardPassword'] as String? ?? '',
      adguardCheckSeconds:
          (json['adguardCheckSeconds'] as int? ?? 15).clamp(5, 120),
      alertEmail: json['alertEmail'] as String? ?? '',
      smtpHost: json['smtpHost'] as String? ?? '',
      smtpPort: (json['smtpPort'] as int? ?? 587).clamp(1, 65535),
      smtpUser: json['smtpUser'] as String? ?? '',
      smtpPassword: json['smtpPassword'] as String? ?? '',
      smtpFrom: json['smtpFrom'] as String? ?? '',
      emailOnAdguardDown: json['emailOnAdguardDown'] != false,
      emailOnProtectionOff: json['emailOnProtectionOff'] != false,
    );
  }

  static double _clampRatio(double v) => v.clamp(0.05, 1.0);

  static List<String> _parseWeekdayPlan(dynamic raw) {
    if (raw is! List) return List<String>.from(defaultWeekdayPlan);
    final out = raw.map((e) => e.toString().trim().toLowerCase()).toList();
    if (out.length != 7) return List<String>.from(defaultWeekdayPlan);
    return out
        .map((e) {
          if (e == 'ecole' || e == 'école') return 'ecole';
          if (e == 'travail' || e == 'work') return 'travail';
          return 'off';
        })
        .toList();
  }

  Map<String, dynamic> toJson() => {
        'latitude': latitude,
        'longitude': longitude,
        'timezone': timezone,
        'calendars': calendars.map((c) => c.toJson()).toList(),
        'idleSeconds': idleSeconds,
        'nightDimHour': nightDimHour,
        'morningHour': morningHour,
        'tuya': tuya.toJson(),
        'devices': devices.map((d) => d.toJson()).toList(),
        'partyListUrl': partyListUrl,
        'nestDeviceName': nestDeviceName,
        'spotifyClientId': spotifyClientId,
        'spotifyClientSecret': spotifyClientSecret,
        'spotifyRefreshToken': spotifyRefreshToken,
        'spotifyNestDeviceId': spotifyNestDeviceId,
        'spotifyPlaylistUri': spotifyPlaylistUri,
        'spotifyVisiblePlaylistIds': spotifyVisiblePlaylistIds,
        'spotifyShowLiked': spotifyShowLiked,
        'blackoutEnabled': blackoutEnabled,
        'blackoutStartHour': blackoutStartHour,
        'blackoutStartMinute': blackoutStartMinute,
        'blackoutEndHour': blackoutEndHour,
        'blackoutEndMinute': blackoutEndMinute,
        'presencePlace': presencePlace,
        'presenceUpdatedAt': presenceUpdatedAt,
        'presenceMode': presenceMode,
        'schoolAddress': schoolAddress,
        'workAddress': workAddress,
        'homeLabel': homeLabel,
        'homeAddress': homeAddress,
        'schoolStartAt': schoolStartAt,
        'workStartAt': workStartAt,
        'weekdayPlan': weekdayPlan,
        'vacationMode': vacationMode,
        'commuteMarginMinutes': commuteMarginMinutes,
        'briefMorningEndHour': briefMorningEndHour,
        'showDayStrip': showDayStrip,
        'showMusic': showMusic,
        'showWeather': showWeather,
        'showCalendar': showCalendar,
        'showClimate': showClimate,
        'showHome': showHome,
        'showParty': showParty,
        'showLsMatches': showLsMatches,
        'showClockSeconds': showClockSeconds,
        'briefEnabled': briefEnabled,
        'autoShowMorningBrief': autoShowMorningBrief,
        'restShowClimate': restShowClimate,
        'restShowWeather': restShowWeather,
        'restShowNextEvent': restShowNextEvent,
        'restMode': restMode,
        'frameoSlideSeconds': frameoSlideSeconds,
        'frameoShuffle': frameoShuffle,
        'frameoShowClock': frameoShowClock,
        'frameoCrossfadeMs': frameoCrossfadeMs,
        'nightDimBrightness': nightDimBrightness,
        'dndBrightness': dndBrightness,
        'dayBrightness': dayBrightness,
        'dataRefreshMinutes': dataRefreshMinutes,
        'deviceSyncMinutes': deviceSyncMinutes,
        'climateRefreshMinutes': climateRefreshMinutes,
        'musicPollSeconds': musicPollSeconds,
        'blackoutPeekSeconds': blackoutPeekSeconds,
        'adguardMonitorEnabled': adguardMonitorEnabled,
        'adguardHost': adguardHost,
        'adguardHttpPort': adguardHttpPort,
        'adguardSecondaryHost': adguardSecondaryHost,
        'adguardSecondaryHttpPort': adguardSecondaryHttpPort,
        'adguardUsername': adguardUsername,
        'adguardPassword': adguardPassword,
        'adguardCheckSeconds': adguardCheckSeconds,
        'alertEmail': alertEmail,
        'smtpHost': smtpHost,
        'smtpPort': smtpPort,
        'smtpUser': smtpUser,
        'smtpPassword': smtpPassword,
        'smtpFrom': smtpFrom,
        'emailOnAdguardDown': emailOnAdguardDown,
        'emailOnProtectionOff': emailOnProtectionOff,
      };

  /// JSON pour l’API portail : secrets masqués (jamais renvoyés en clair).
  Map<String, dynamic> toRedactedJson() {
    final m = toJson();
    void mask(String key) {
      final v = (m[key] as String? ?? '').trim();
      m[key] = v.isEmpty ? '' : '••••••••';
    }

    mask('spotifyClientSecret');
    mask('spotifyRefreshToken');
    mask('adguardPassword');
    mask('smtpPassword');
    final tuya = Map<String, dynamic>.from(m['tuya'] as Map? ?? {});
    final ts = (tuya['accessSecret'] as String? ?? '').trim();
    tuya['accessSecret'] = ts.isEmpty ? '' : '••••••••';
    m['tuya'] = tuya;
    return m;
  }

  /// Conserve les secrets existants si le client envoie vide / masqué.
  AppConfig withPreservedSecrets(AppConfig previous) {
    var next = this;
    bool blankOrMasked(String v) {
      final t = v.trim();
      return t.isEmpty || t.startsWith('••');
    }

    if (blankOrMasked(spotifyClientSecret) &&
        previous.spotifyClientSecret.trim().isNotEmpty) {
      next = next.copyWith(spotifyClientSecret: previous.spotifyClientSecret);
    }
    if (blankOrMasked(spotifyRefreshToken) &&
        previous.spotifyRefreshToken.trim().isNotEmpty) {
      next = next.copyWith(spotifyRefreshToken: previous.spotifyRefreshToken);
    }
    if (blankOrMasked(adguardPassword) &&
        previous.adguardPassword.trim().isNotEmpty) {
      next = next.copyWith(adguardPassword: previous.adguardPassword);
    }
    if (blankOrMasked(smtpPassword) &&
        previous.smtpPassword.trim().isNotEmpty) {
      next = next.copyWith(smtpPassword: previous.smtpPassword);
    }
    if (blankOrMasked(tuya.accessSecret) &&
        previous.tuya.accessSecret.trim().isNotEmpty) {
      next = next.copyWith(
        tuya: tuya.copyWith(accessSecret: previous.tuya.accessSecret),
      );
    }
    return next;
  }

  AppConfig copyWith({
    double? latitude,
    double? longitude,
    String? timezone,
    List<CalendarSource>? calendars,
    int? idleSeconds,
    int? nightDimHour,
    int? morningHour,
    List<DeviceConfig>? devices,
    TuyaConfig? tuya,
    String? partyListUrl,
    String? nestDeviceName,
    String? spotifyClientId,
    String? spotifyClientSecret,
    String? spotifyRefreshToken,
    String? spotifyNestDeviceId,
    String? spotifyPlaylistUri,
    List<String>? spotifyVisiblePlaylistIds,
    bool? spotifyShowLiked,
    bool? blackoutEnabled,
    int? blackoutStartHour,
    int? blackoutStartMinute,
    int? blackoutEndHour,
    int? blackoutEndMinute,
    String? presencePlace,
    String? presenceUpdatedAt,
    String? presenceMode,
    String? schoolAddress,
    String? workAddress,
    String? homeLabel,
    String? homeAddress,
    String? schoolStartAt,
    String? workStartAt,
    List<String>? weekdayPlan,
    bool? vacationMode,
    int? commuteMarginMinutes,
    int? briefMorningEndHour,
    bool? showDayStrip,
    bool? showMusic,
    bool? showWeather,
    bool? showCalendar,
    bool? showClimate,
    bool? showHome,
    bool? showParty,
    bool? showLsMatches,
    bool? showClockSeconds,
    bool? briefEnabled,
    bool? autoShowMorningBrief,
    bool? restShowClimate,
    bool? restShowWeather,
    bool? restShowNextEvent,
    String? restMode,
    int? frameoSlideSeconds,
    bool? frameoShuffle,
    bool? frameoShowClock,
    int? frameoCrossfadeMs,
    double? nightDimBrightness,
    double? dndBrightness,
    double? dayBrightness,
    int? dataRefreshMinutes,
    int? deviceSyncMinutes,
    int? climateRefreshMinutes,
    int? musicPollSeconds,
    int? blackoutPeekSeconds,
    bool? adguardMonitorEnabled,
    String? adguardHost,
    int? adguardHttpPort,
    String? adguardSecondaryHost,
    int? adguardSecondaryHttpPort,
    String? adguardUsername,
    String? adguardPassword,
    int? adguardCheckSeconds,
    String? alertEmail,
    String? smtpHost,
    int? smtpPort,
    String? smtpUser,
    String? smtpPassword,
    String? smtpFrom,
    bool? emailOnAdguardDown,
    bool? emailOnProtectionOff,
  }) {
    return AppConfig(
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      timezone: timezone ?? this.timezone,
      calendars: calendars ?? this.calendars,
      idleSeconds: idleSeconds ?? this.idleSeconds,
      nightDimHour: nightDimHour ?? this.nightDimHour,
      morningHour: morningHour ?? this.morningHour,
      devices: devices ?? this.devices,
      tuya: tuya ?? this.tuya,
      partyListUrl: partyListUrl ?? this.partyListUrl,
      nestDeviceName: nestDeviceName ?? this.nestDeviceName,
      spotifyClientId: spotifyClientId ?? this.spotifyClientId,
      spotifyClientSecret: spotifyClientSecret ?? this.spotifyClientSecret,
      spotifyRefreshToken: spotifyRefreshToken ?? this.spotifyRefreshToken,
      spotifyNestDeviceId:
          spotifyNestDeviceId ?? this.spotifyNestDeviceId,
      spotifyPlaylistUri: spotifyPlaylistUri ?? this.spotifyPlaylistUri,
      spotifyVisiblePlaylistIds:
          spotifyVisiblePlaylistIds ?? this.spotifyVisiblePlaylistIds,
      spotifyShowLiked: spotifyShowLiked ?? this.spotifyShowLiked,
      blackoutEnabled: blackoutEnabled ?? this.blackoutEnabled,
      blackoutStartHour: blackoutStartHour ?? this.blackoutStartHour,
      blackoutStartMinute: blackoutStartMinute ?? this.blackoutStartMinute,
      blackoutEndHour: blackoutEndHour ?? this.blackoutEndHour,
      blackoutEndMinute: blackoutEndMinute ?? this.blackoutEndMinute,
      presencePlace: presencePlace ?? this.presencePlace,
      presenceUpdatedAt: presenceUpdatedAt ?? this.presenceUpdatedAt,
      presenceMode: presenceMode ?? this.presenceMode,
      schoolAddress: schoolAddress ?? this.schoolAddress,
      workAddress: workAddress ?? this.workAddress,
      homeLabel: homeLabel ?? this.homeLabel,
      homeAddress: homeAddress ?? this.homeAddress,
      schoolStartAt: schoolStartAt ?? this.schoolStartAt,
      workStartAt: workStartAt ?? this.workStartAt,
      weekdayPlan: weekdayPlan ?? this.weekdayPlan,
      vacationMode: vacationMode ?? this.vacationMode,
      commuteMarginMinutes:
          commuteMarginMinutes ?? this.commuteMarginMinutes,
      briefMorningEndHour:
          briefMorningEndHour ?? this.briefMorningEndHour,
      showDayStrip: showDayStrip ?? this.showDayStrip,
      showMusic: showMusic ?? this.showMusic,
      showWeather: showWeather ?? this.showWeather,
      showCalendar: showCalendar ?? this.showCalendar,
      showClimate: showClimate ?? this.showClimate,
      showHome: showHome ?? this.showHome,
      showParty: showParty ?? this.showParty,
      showLsMatches: showLsMatches ?? this.showLsMatches,
      showClockSeconds: showClockSeconds ?? this.showClockSeconds,
      briefEnabled: briefEnabled ?? this.briefEnabled,
      autoShowMorningBrief:
          autoShowMorningBrief ?? this.autoShowMorningBrief,
      restShowClimate: restShowClimate ?? this.restShowClimate,
      restShowWeather: restShowWeather ?? this.restShowWeather,
      restShowNextEvent: restShowNextEvent ?? this.restShowNextEvent,
      restMode: restMode ?? this.restMode,
      frameoSlideSeconds: frameoSlideSeconds ?? this.frameoSlideSeconds,
      frameoShuffle: frameoShuffle ?? this.frameoShuffle,
      frameoShowClock: frameoShowClock ?? this.frameoShowClock,
      frameoCrossfadeMs: frameoCrossfadeMs ?? this.frameoCrossfadeMs,
      nightDimBrightness: nightDimBrightness ?? this.nightDimBrightness,
      dndBrightness: dndBrightness ?? this.dndBrightness,
      dayBrightness: dayBrightness ?? this.dayBrightness,
      dataRefreshMinutes: dataRefreshMinutes ?? this.dataRefreshMinutes,
      deviceSyncMinutes: deviceSyncMinutes ?? this.deviceSyncMinutes,
      climateRefreshMinutes:
          climateRefreshMinutes ?? this.climateRefreshMinutes,
      musicPollSeconds: musicPollSeconds ?? this.musicPollSeconds,
      blackoutPeekSeconds:
          blackoutPeekSeconds ?? this.blackoutPeekSeconds,
      adguardMonitorEnabled:
          adguardMonitorEnabled ?? this.adguardMonitorEnabled,
      adguardHost: adguardHost ?? this.adguardHost,
      adguardHttpPort: adguardHttpPort ?? this.adguardHttpPort,
      adguardSecondaryHost:
          adguardSecondaryHost ?? this.adguardSecondaryHost,
      adguardSecondaryHttpPort:
          adguardSecondaryHttpPort ?? this.adguardSecondaryHttpPort,
      adguardUsername: adguardUsername ?? this.adguardUsername,
      adguardPassword: adguardPassword ?? this.adguardPassword,
      adguardCheckSeconds: adguardCheckSeconds ?? this.adguardCheckSeconds,
      alertEmail: alertEmail ?? this.alertEmail,
      smtpHost: smtpHost ?? this.smtpHost,
      smtpPort: smtpPort ?? this.smtpPort,
      smtpUser: smtpUser ?? this.smtpUser,
      smtpPassword: smtpPassword ?? this.smtpPassword,
      smtpFrom: smtpFrom ?? this.smtpFrom,
      emailOnAdguardDown: emailOnAdguardDown ?? this.emailOnAdguardDown,
      emailOnProtectionOff:
          emailOnProtectionOff ?? this.emailOnProtectionOff,
    );
  }
}

/// Un agenda iCal avec une mention (famille / perso / …).
class CalendarSource {
  const CalendarSource({
    required this.id,
    required this.name,
    required this.label,
    required this.url,
  });

  final String id;
  final String name;

  /// Mention affichée : famille | perso | travail | autre
  final String label;
  final String url;

  factory CalendarSource.fromJson(Map<String, dynamic> json) {
    return CalendarSource(
      id: json['id'] as String? ?? 'cal',
      name: json['name'] as String? ?? 'Agenda',
      label: (json['label'] as String? ?? 'perso').toLowerCase(),
      url: json['url'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'label': label,
        'url': url,
      };
}

class TuyaConfig {
  const TuyaConfig({
    this.accessId = '',
    this.accessSecret = '',
    this.endpoint = 'https://openapi-weaz.tuyaeu.com',
  });

  final String accessId;
  final String accessSecret;
  final String endpoint;

  bool get isConfigured =>
      accessId.trim().isNotEmpty && accessSecret.trim().isNotEmpty;

  factory TuyaConfig.fromJson(Map<String, dynamic> json) {
    return TuyaConfig(
      accessId: json['accessId'] as String? ?? '',
      accessSecret: json['accessSecret'] as String? ?? '',
      endpoint: json['endpoint'] as String? ?? 'https://openapi-weaz.tuyaeu.com',
    );
  }

  Map<String, dynamic> toJson() => {
        'accessId': accessId,
        'accessSecret': accessSecret,
        'endpoint': endpoint,
      };

  TuyaConfig copyWith({
    String? accessId,
    String? accessSecret,
    String? endpoint,
  }) {
    return TuyaConfig(
      accessId: accessId ?? this.accessId,
      accessSecret: accessSecret ?? this.accessSecret,
      endpoint: endpoint ?? this.endpoint,
    );
  }
}

class DeviceConfig {
  const DeviceConfig({
    required this.id,
    required this.name,
    required this.kind,
    this.provider = 'http',
    this.onUrl,
    this.offUrl,
    this.stateUrl,
    this.tuyaDeviceId,
    this.tuyaLocalKey,
    this.tuyaLocalIp,
    this.tuyaSwitchCode,
  });

  final String id;
  final String name;
  final String kind;

  /// http | tuya | demo
  final String provider;
  final String? onUrl;
  final String? offUrl;
  final String? stateUrl;
  final String? tuyaDeviceId;

  /// Clé locale LAN (tinytuya) — contrôle sans cloud / sans quota.
  final String? tuyaLocalKey;
  final String? tuyaLocalIp;

  /// Code DP switch connu (ex. switch_led) pour éviter un status cloud.
  final String? tuyaSwitchCode;

  bool get isLight => kind == 'light' || kind == 'lampe';

  bool get hasLocalTuya {
    final id = tuyaDeviceId?.trim() ?? '';
    final key = tuyaLocalKey?.trim() ?? '';
    return id.isNotEmpty && key.isNotEmpty;
  }

  bool get isSensor {
    if (kind == 'sensor' ||
        kind == 'temperature' ||
        kind == 'temp' ||
        kind == 'climate' ||
        kind == 'humidite' ||
        kind == 'humidity') {
      return true;
    }
    final n = name.toLowerCase();
    return n.contains('temp') ||
        n.contains('humid') ||
        n.contains('sjm') ||
        n.contains('capteur');
  }

  bool get isTuya =>
      provider == 'tuya' ||
      (tuyaDeviceId != null && tuyaDeviceId!.trim().isNotEmpty);

  bool get isDemo {
    if (isTuya) return tuyaDeviceId == null || tuyaDeviceId!.trim().isEmpty;
    return (onUrl == null || onUrl!.isEmpty) &&
        (offUrl == null || offUrl!.isEmpty);
  }

  factory DeviceConfig.fromJson(Map<String, dynamic> json) {
    final tuyaId = json['tuyaDeviceId'] as String?;
    var provider = json['provider'] as String? ?? 'http';
    if (provider == 'http' && tuyaId != null && tuyaId.trim().isNotEmpty) {
      provider = 'tuya';
    }
    return DeviceConfig(
      id: json['id'] as String? ?? 'device',
      name: json['name'] as String? ?? 'Appareil',
      kind: json['kind'] as String? ?? 'light',
      provider: provider,
      onUrl: json['onUrl'] as String?,
      offUrl: json['offUrl'] as String?,
      stateUrl: json['stateUrl'] as String?,
      tuyaDeviceId: tuyaId,
      tuyaLocalKey: json['tuyaLocalKey'] as String?,
      tuyaLocalIp: json['tuyaLocalIp'] as String?,
      tuyaSwitchCode: json['tuyaSwitchCode'] as String?,
    );
  }

  DeviceConfig copyWith({
    String? id,
    String? name,
    String? kind,
    String? provider,
    String? onUrl,
    String? offUrl,
    String? stateUrl,
    String? tuyaDeviceId,
    String? tuyaLocalKey,
    String? tuyaLocalIp,
    String? tuyaSwitchCode,
  }) {
    return DeviceConfig(
      id: id ?? this.id,
      name: name ?? this.name,
      kind: kind ?? this.kind,
      provider: provider ?? this.provider,
      onUrl: onUrl ?? this.onUrl,
      offUrl: offUrl ?? this.offUrl,
      stateUrl: stateUrl ?? this.stateUrl,
      tuyaDeviceId: tuyaDeviceId ?? this.tuyaDeviceId,
      tuyaLocalKey: tuyaLocalKey ?? this.tuyaLocalKey,
      tuyaLocalIp: tuyaLocalIp ?? this.tuyaLocalIp,
      tuyaSwitchCode: tuyaSwitchCode ?? this.tuyaSwitchCode,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'kind': kind,
        'provider': provider,
        if (onUrl != null && onUrl!.isNotEmpty) 'onUrl': onUrl,
        if (offUrl != null && offUrl!.isNotEmpty) 'offUrl': offUrl,
        if (stateUrl != null && stateUrl!.isNotEmpty) 'stateUrl': stateUrl,
        if (tuyaDeviceId != null && tuyaDeviceId!.isNotEmpty)
          'tuyaDeviceId': tuyaDeviceId,
        if (tuyaLocalKey != null && tuyaLocalKey!.isNotEmpty)
          'tuyaLocalKey': tuyaLocalKey,
        if (tuyaLocalIp != null && tuyaLocalIp!.isNotEmpty)
          'tuyaLocalIp': tuyaLocalIp,
        if (tuyaSwitchCode != null && tuyaSwitchCode!.isNotEmpty)
          'tuyaSwitchCode': tuyaSwitchCode,
      };
}

/// Etat runtime d'une lampe (sync Tuya / UI).
class DeviceLightState {
  const DeviceLightState({
    this.on = false,
    this.brightness = 0.7,
    this.hue = 40,
    this.saturation = 0.6,
    this.supportsColor = false,
    this.supportsBrightness = false,
    this.online = true,
    this.error,
  });

  final bool on;
  final double brightness; // 0..1
  final double hue; // 0..360
  final double saturation; // 0..1
  final bool supportsColor;
  final bool supportsBrightness;
  final bool online;
  final String? error;

  DeviceLightState copyWith({
    bool? on,
    double? brightness,
    double? hue,
    double? saturation,
    bool? supportsColor,
    bool? supportsBrightness,
    bool? online,
    String? error,
    bool clearError = false,
  }) {
    return DeviceLightState(
      on: on ?? this.on,
      brightness: brightness ?? this.brightness,
      hue: hue ?? this.hue,
      saturation: saturation ?? this.saturation,
      supportsColor: supportsColor ?? this.supportsColor,
      supportsBrightness: supportsBrightness ?? this.supportsBrightness,
      online: online ?? this.online,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class WeatherDay {
  const WeatherDay({
    required this.date,
    required this.code,
    required this.maxTemp,
    required this.minTemp,
  });

  final DateTime date;
  final int code;
  final double maxTemp;
  final double minTemp;
}

class WeatherHour {
  const WeatherHour({
    required this.time,
    required this.code,
    required this.temperature,
    this.precipMm = 0,
  });

  final DateTime time;
  final int code;
  final double temperature;
  final double precipMm;
}

class WeatherSnapshot {
  const WeatherSnapshot({
    required this.temperature,
    required this.code,
    required this.windKmh,
    required this.maxTemp,
    required this.minTemp,
    this.humidity,
    this.tomorrowCode,
    this.tomorrowMax,
    this.tomorrowMin,
    this.days = const [],
    this.hours = const [],
    this.placeName,
    this.isRaining = false,
    this.rainEndsAt,
  });

  final double temperature;
  final int code;
  final double windKmh;
  final double maxTemp;
  final double minTemp;
  final double? humidity;
  final int? tomorrowCode;
  final double? tomorrowMax;
  final double? tomorrowMin;
  final List<WeatherDay> days;
  /// Prochaines heures (typiquement 12).
  final List<WeatherHour> hours;
  final String? placeName;
  /// Pluie / averses / orage en cours.
  final bool isRaining;
  /// Prochaine heure sans précipitation significative.
  final DateTime? rainEndsAt;
}

class CalendarEvent {
  const CalendarEvent({
    required this.start,
    required this.title,
    this.allDay = false,
    this.label = 'perso',
    this.calendarName = '',
  });

  final DateTime start;
  final String title;
  final bool allDay;
  final String label;
  final String calendarName;
}

class PartyGuest {
  const PartyGuest({
    required this.firstName,
    required this.lastName,
    this.phone,
    this.note,
  });

  final String firstName;
  final String lastName;
  final String? phone;
  final String? note;

  String get fullName => '$firstName $lastName'.trim();

  factory PartyGuest.fromJson(Map<String, dynamic> json) {
    return PartyGuest(
      firstName: json['firstName'] as String? ?? '',
      lastName: json['lastName'] as String? ?? '',
      phone: json['phone'] as String?,
      note: json['note'] as String?,
    );
  }
}

class LsMatch {
  const LsMatch({
    required this.competition,
    required this.date,
    required this.kickoff,
    required this.venue,
    required this.homeTeam,
    required this.awayTeam,
    this.id,
    this.status = 'NOT STARTED',
    this.homeScore,
    this.awayScore,
    this.isLive = false,
    this.homeShort = '',
    this.awayShort = '',
    this.homeLogoUrl = '',
    this.awayLogoUrl = '',
  });

  final String? id;
  final String competition;
  final DateTime date;
  final String kickoff;
  final String venue;
  final String homeTeam;
  final String awayTeam;
  final String status;
  final int? homeScore;
  final int? awayScore;
  final bool isLive;
  final String homeShort;
  final String awayShort;
  final String homeLogoUrl;
  final String awayLogoUrl;

  static const lsName = 'FC Lausanne-Sport';

  bool get isHome => homeTeam.toLowerCase().contains('lausanne');
  String get opponent => isHome ? awayTeam : homeTeam;

  String get shortOpponent {
    final o = opponent
        .replaceFirst(RegExp(r'^FC\s+', caseSensitive: false), '')
        .replaceFirst(RegExp(r'^BSC\s+', caseSensitive: false), '')
        .replaceFirst(RegExp(r'^Grasshopper Club\s*', caseSensitive: false), 'GC ')
        .replaceFirst(RegExp(r'\s+1879$'), '')
        .replaceFirst(RegExp(r'\s+Zürich$', caseSensitive: false), '')
        .trim();
    return o.isEmpty ? opponent : o;
  }

  String get homeLabel {
    final s = homeShort.trim();
    if (s.isNotEmpty) return s;
    return isHome ? 'LS' : shortOpponent;
  }

  String get awayLabel {
    final s = awayShort.trim();
    if (s.isNotEmpty) return s;
    return isHome ? shortOpponent : 'LS';
  }

  bool get isFinished =>
      status.toUpperCase().contains('FINISHED') ||
      status.toUpperCase().contains('ENDED');

  bool get hasScore => homeScore != null && awayScore != null;

  bool get isToday {
    final now = DateTime.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }

  /// Toujours "Lausanne-Sport vs …"
  String get vsLabel => 'Lausanne-Sport vs $shortOpponent';

  /// Compact pour la carte veille : « LS vs Sion ».
  String get vsShortLabel => 'LS vs $shortOpponent';

  String get venueLabel => isHome ? 'À domicile' : 'À l\'extérieur';

  String get scoreLabel {
    if (!hasScore) return '–';
    return '$homeScore – $awayScore';
  }

  String get statusLabel {
    if (isLive) return 'EN DIRECT';
    if (isFinished) return 'TERMINÉ';
    return kickoff;
  }

  LsMatch copyWith({
    String? id,
    String? competition,
    DateTime? date,
    String? kickoff,
    String? venue,
    String? homeTeam,
    String? awayTeam,
    String? status,
    int? homeScore,
    int? awayScore,
    bool? isLive,
    String? homeShort,
    String? awayShort,
  }) {
    return LsMatch(
      id: id ?? this.id,
      competition: competition ?? this.competition,
      date: date ?? this.date,
      kickoff: kickoff ?? this.kickoff,
      venue: venue ?? this.venue,
      homeTeam: homeTeam ?? this.homeTeam,
      awayTeam: awayTeam ?? this.awayTeam,
      status: status ?? this.status,
      homeScore: homeScore ?? this.homeScore,
      awayScore: awayScore ?? this.awayScore,
      isLive: isLive ?? this.isLive,
      homeShort: homeShort ?? this.homeShort,
      awayShort: awayShort ?? this.awayShort,
    );
  }
}

class PartySnapshot {
  const PartySnapshot({
    required this.partyName,
    required this.partyDate,
    required this.expiresAt,
    required this.guests,
    required this.blacklist,
    required this.readOnly,
  });

  final String partyName;
  final DateTime? partyDate;
  final DateTime? expiresAt;
  final List<PartyGuest> guests;
  final List<PartyGuest> blacklist;
  final bool readOnly;

  int get guestCount => guests.length;
  int get blacklistCount => blacklist.length;

  factory PartySnapshot.fromJson(Map<String, dynamic> json) {
    DateTime? parseDate(dynamic v) {
      if (v is! String || v.isEmpty) return null;
      return DateTime.tryParse(v)?.toLocal();
    }

    return PartySnapshot(
      partyName: json['partyName'] as String? ?? 'Fête',
      partyDate: parseDate(json['partyDate']),
      expiresAt: parseDate(json['expiresAt']),
      guests: (json['guests'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(PartyGuest.fromJson)
          .toList(),
      blacklist: (json['blacklist'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(PartyGuest.fromJson)
          .toList(),
      readOnly: json['readOnly'] as bool? ?? true,
    );
  }
}
