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
    this.nestDeviceName = 'Salon',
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
    this.blackoutWeekendStartHour = 23,
    this.blackoutWeekendStartMinute = 0,
    this.blackoutWeekendEndHour = 7,
    this.blackoutWeekendEndMinute = 0,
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
    this.showMusic = true,
    this.showWeather = true,
    this.showCalendar = true,
    this.showHome = true,
    this.showClockSeconds = true,
    this.briefEnabled = false,
    this.autoShowMorningBrief = false,
    this.restShowClimate = false,
    this.restShowWeather = true,
    this.restShowNextEvent = true,
    this.restShowSnow = true,
    this.restMode = 'classic',
    this.nightDimBrightness = 0.45,
    this.dndBrightness = 0.18,
    this.dayBrightness = 1.0,
    this.dataRefreshMinutes = 2,
    this.deviceSyncMinutes = 2,
    this.climateRefreshMinutes = 10,
    this.musicPollSeconds = 5,
    this.blackoutPeekSeconds = 12,
    this.alertEmail = '',
    this.smtpHost = '',
    this.smtpPort = 587,
    this.smtpUser = '',
    this.smtpPassword = '',
    this.smtpFrom = '',
    this.wallpaperId = '',
    this.ntfyServer = 'https://ntfy.sh',
    this.ntfyTopic = '',
    this.ntfyToken = '',
    this.ntfyListen = true,
    this.announcements = AppConfig.defaultAnnouncements,
    this.monitoredServices = AppConfig.defaultMonitoredServices,
    this.serviceProbeSeconds = 10,
    this.menuPages = AppConfig.defaultMenuPages,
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

  /// Nom Spotify Connect / Nest (ex. « Salon »).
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
  /// Horaires semaine (lun–ven).
  final int blackoutStartHour;
  final int blackoutStartMinute;
  final int blackoutEndHour;
  final int blackoutEndMinute;
  /// Horaires week-end (sam–dim).
  final int blackoutWeekendStartHour;
  final int blackoutWeekendStartMinute;
  final int blackoutWeekendEndHour;
  final int blackoutWeekendEndMinute;

  /// Dernier village / lieu envoyé par le téléphone (« Où je suis »).
  final String presencePlace;
  final String presenceUpdatedAt;

  /// live | disabled | fake
  final String presenceMode;

  /// Destinations brief matin (fallback local).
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
  final bool showMusic;
  final bool showWeather;
  final bool showCalendar;
  final bool showHome;
  final bool showClockSeconds;

  /// Brief matin (fallback).
  /// Obsolète : forcé à false depuis les réglages (plus d'UI Trajets).
  final bool briefEnabled;
  final bool autoShowMorningBrief;

  /// Contenu affiché en mode repos.
  /// Obsolète : le climat n'est plus affiché sur le mural (champ conservé pour le JSON).
  final bool restShowClimate;
  final bool restShowWeather;
  final bool restShowNextEvent;

  /// Neige animée (tableau + veille + splash).
  final bool restShowSnow;

  /// Veille : toujours `classic` (anciennes configs `frameo` sont coercées).
  final String restMode;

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

  /// Alertes e-mail (SMTP).
  final String alertEmail;
  final String smtpHost;
  final int smtpPort;
  final String smtpUser;
  final String smtpPassword;
  final String smtpFrom;

  /// Fond d’écran uploadé (`/var/lib/salon/wallpapers/<id>`), vide = sunset asset.
  final String wallpaperId;

  /// Serveur ntfy (ex. https://ntfy.sh) + topic famille pour les annonces.
  final String ntfyServer;
  final String ntfyTopic;

  /// Token Bearer ntfy (topics privés), optionnel.
  final String ntfyToken;

  /// Écoute le topic pour afficher les notifs sur le mural (veille incluse).
  final bool ntfyListen;
  final List<AnnouncementPreset> announcements;

  /// Services LAN à surveiller (Scan to mail, etc.).
  final List<MonitoredService> monitoredServices;

  /// Intervalle de sonde HTTP (secondes).
  final int serviceProbeSeconds;

  /// Pages du menu mural (ordre + activées). Accueil toujours présent.
  final List<MenuPageEntry> menuPages;

  static const defaultMonitoredServices = <MonitoredService>[
    MonitoredService(
      id: 'scan-to-mail',
      name: 'Scan to mail',
      url: 'http://192.168.0.34:5090/',
      enabled: true,
      icon: 'document_scanner',
      description: 'Envoie les scans de l’imprimante vers la messagerie.',
    ),
  ];

  static const defaultWeekdayPlan = [
    'ecole',
    'ecole',
    'ecole',
    'travail',
    'travail',
    'off',
    'off',
  ];

  static const defaultAnnouncements = <AnnouncementPreset>[
    AnnouncementPreset(
      id: 'table',
      title: 'À table',
      body: 'À table ! On vous attend.',
      icon: 'restaurant',
    ),
    AnnouncementPreset(
      id: 'part5',
      title: 'On part dans 5 min',
      body: 'On part dans 5 minutes — chaussures et sacs.',
      icon: 'directions_run',
    ),
    AnnouncementPreset(
      id: 'devoirs',
      title: 'Silence / devoirs',
      body: 'Silence — moment devoirs / concentration.',
      icon: 'school',
    ),
    AnnouncementPreset(
      id: 'descend',
      title: 'Qui descend ?',
      body: 'Qui peut descendre un instant ?',
      icon: 'stairs',
    ),
    AnnouncementPreset(
      id: 'bonnenuit',
      title: 'Bonne nuit',
      body: 'Bonne nuit — écrans off, dodo.',
      icon: 'bedtime',
    ),
  ];

  bool get ntfyConfigured => ntfyTopic.trim().isNotEmpty;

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

  /// Week-end élargi : ven–dim (la nuit du vendredi suit déjà l’horaire WE).
  static bool _isWeekendDay(DateTime d) =>
      d.weekday == DateTime.friday ||
      d.weekday == DateTime.saturday ||
      d.weekday == DateTime.sunday;

  (int start, int end) _blackoutWindowFor(DateTime day) {
    if (_isWeekendDay(day)) {
      return (
        blackoutWeekendStartHour.clamp(0, 23) * 60 +
            blackoutWeekendStartMinute.clamp(0, 59),
        blackoutWeekendEndHour.clamp(0, 23) * 60 +
            blackoutWeekendEndMinute.clamp(0, 59),
      );
    }
    return (
      blackoutStartHour.clamp(0, 23) * 60 + blackoutStartMinute.clamp(0, 59),
      blackoutEndHour.clamp(0, 23) * 60 + blackoutEndMinute.clamp(0, 59),
    );
  }

  /// true si [now] est dans la plage d'extinction (semaine / week-end séparés,
  /// gère le passage minuit — la nuit appartenant au jour où elle a commencé).
  bool isBlackoutActive(DateTime now) {
    if (!blackoutEnabled) return false;
    final mins = now.hour * 60 + now.minute;
    final yesterday = now.subtract(const Duration(days: 1));
    final today = _blackoutWindowFor(now);
    final yest = _blackoutWindowFor(yesterday);

    // Suite d’une plage overnight commencée hier.
    if (yest.$1 != yest.$2 && yest.$1 > yest.$2 && mins < yest.$2) {
      return true;
    }
    if (today.$1 == today.$2) return false;
    if (today.$1 < today.$2) {
      return mins >= today.$1 && mins < today.$2;
    }
    // Overnight aujourd’hui : actif après le début.
    return mins >= today.$1;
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
      nestDeviceName: json['nestDeviceName'] as String? ?? 'Salon',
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
      blackoutWeekendStartHour: json['blackoutWeekendStartHour'] as int? ??
          json['blackoutStartHour'] as int? ??
          23,
      blackoutWeekendStartMinute:
          json['blackoutWeekendStartMinute'] as int? ??
              json['blackoutStartMinute'] as int? ??
              0,
      blackoutWeekendEndHour: json['blackoutWeekendEndHour'] as int? ??
          json['blackoutEndHour'] as int? ??
          7,
      blackoutWeekendEndMinute: json['blackoutWeekendEndMinute'] as int? ??
          json['blackoutEndMinute'] as int? ??
          0,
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
      showMusic: json['showMusic'] != false,
      showWeather: json['showWeather'] != false,
      showCalendar: json['showCalendar'] != false,
      showHome: json['showHome'] != false,
      showClockSeconds: json['showClockSeconds'] != false,
      briefEnabled: json['briefEnabled'] == true,
      autoShowMorningBrief: json['autoShowMorningBrief'] == true,
      restShowClimate: json['restShowClimate'] == true,
      restShowWeather: json['restShowWeather'] != false,
      restShowNextEvent: json['restShowNextEvent'] != false,
      restShowSnow: json['restShowSnow'] != false,
      restMode: 'classic',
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
          (json['musicPollSeconds'] as int? ?? 5).clamp(3, 60),
      blackoutPeekSeconds:
          (json['blackoutPeekSeconds'] as int? ?? 12).clamp(3, 120),
      alertEmail: json['alertEmail'] as String? ?? '',
      smtpHost: json['smtpHost'] as String? ?? '',
      smtpPort: (json['smtpPort'] as int? ?? 587).clamp(1, 65535),
      smtpUser: json['smtpUser'] as String? ?? '',
      smtpPassword: json['smtpPassword'] as String? ?? '',
      smtpFrom: json['smtpFrom'] as String? ?? '',
      wallpaperId: json['wallpaperId'] as String? ?? '',
      ntfyServer: (json['ntfyServer'] as String?)?.trim().isNotEmpty == true
          ? (json['ntfyServer'] as String).trim()
          : 'https://ntfy.sh',
      ntfyTopic: json['ntfyTopic'] as String? ?? '',
      ntfyToken: json['ntfyToken'] as String? ?? '',
      ntfyListen: json['ntfyListen'] as bool? ?? true,
      announcements: _parseAnnouncements(json['announcements']),
      monitoredServices: _parseMonitoredServices(json['monitoredServices']),
      serviceProbeSeconds:
          (json['serviceProbeSeconds'] as int? ?? 10).clamp(5, 300),
      menuPages: _parseMenuPages(json['menuPages']),
    );
  }

  static double _clampRatio(double v) => v.clamp(0.05, 1.0);

  static List<AnnouncementPreset> _parseAnnouncements(dynamic raw) {
    if (raw is! List || raw.isEmpty) {
      return List<AnnouncementPreset>.from(defaultAnnouncements);
    }
    final out = <AnnouncementPreset>[];
    for (final item in raw) {
      if (item is! Map) continue;
      final parsed =
          AnnouncementPreset.fromJson(Map<String, dynamic>.from(item));
      if (parsed != null) out.add(parsed);
    }
    return out.isEmpty
        ? List<AnnouncementPreset>.from(defaultAnnouncements)
        : out;
  }

  static List<MonitoredService> _parseMonitoredServices(dynamic raw) {
    if (raw is! List) {
      return List<MonitoredService>.from(defaultMonitoredServices);
    }
    if (raw.isEmpty) return const [];
    final out = <MonitoredService>[];
    for (final item in raw) {
      if (item is! Map) continue;
      final parsed =
          MonitoredService.fromJson(Map<String, dynamic>.from(item));
      if (parsed != null) out.add(parsed);
    }
    return out;
  }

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
        'blackoutWeekendStartHour': blackoutWeekendStartHour,
        'blackoutWeekendStartMinute': blackoutWeekendStartMinute,
        'blackoutWeekendEndHour': blackoutWeekendEndHour,
        'blackoutWeekendEndMinute': blackoutWeekendEndMinute,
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
        'showMusic': showMusic,
        'showWeather': showWeather,
        'showCalendar': showCalendar,
        'showHome': showHome,
        'showClockSeconds': showClockSeconds,
        'briefEnabled': briefEnabled,
        'autoShowMorningBrief': autoShowMorningBrief,
        'restShowClimate': restShowClimate,
        'restShowWeather': restShowWeather,
        'restShowNextEvent': restShowNextEvent,
        'restShowSnow': restShowSnow,
        'restMode': 'classic',
        'nightDimBrightness': nightDimBrightness,
        'dndBrightness': dndBrightness,
        'dayBrightness': dayBrightness,
        'dataRefreshMinutes': dataRefreshMinutes,
        'deviceSyncMinutes': deviceSyncMinutes,
        'climateRefreshMinutes': climateRefreshMinutes,
        'musicPollSeconds': musicPollSeconds,
        'blackoutPeekSeconds': blackoutPeekSeconds,
        'alertEmail': alertEmail,
        'smtpHost': smtpHost,
        'smtpPort': smtpPort,
        'smtpUser': smtpUser,
        'smtpPassword': smtpPassword,
        'smtpFrom': smtpFrom,
        'wallpaperId': wallpaperId,
        'ntfyServer': ntfyServer,
        'ntfyTopic': ntfyTopic,
        'ntfyToken': ntfyToken,
        'ntfyListen': ntfyListen,
        'announcements': announcements.map((a) => a.toJson()).toList(),
        'monitoredServices':
            monitoredServices.map((s) => s.toJson()).toList(),
        'serviceProbeSeconds': serviceProbeSeconds,
        'menuPages': menuPages.map((p) => p.toJson()).toList(),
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
    mask('smtpPassword');
    mask('ntfyToken');
    final tuya = Map<String, dynamic>.from(m['tuya'] as Map? ?? {});
    final ts = (tuya['accessSecret'] as String? ?? '').trim();
    tuya['accessSecret'] = ts.isEmpty ? '' : '••••••••';
    m['tuya'] = tuya;
    // Clés locales appareils (LAN) — jamais renvoyées au portail.
    final devices = (m['devices'] as List?) ?? const [];
    m['devices'] = devices.map((raw) {
      if (raw is! Map) return raw;
      final d = Map<String, dynamic>.from(raw);
      final lk = (d['tuyaLocalKey'] as String? ?? '').trim();
      if (lk.isNotEmpty) d['tuyaLocalKey'] = '••••••••';
      return d;
    }).toList();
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
    if (blankOrMasked(smtpPassword) &&
        previous.smtpPassword.trim().isNotEmpty) {
      next = next.copyWith(smtpPassword: previous.smtpPassword);
    }
    if (blankOrMasked(ntfyToken) && previous.ntfyToken.trim().isNotEmpty) {
      next = next.copyWith(ntfyToken: previous.ntfyToken);
    }
    if (blankOrMasked(tuya.accessSecret) &&
        previous.tuya.accessSecret.trim().isNotEmpty) {
      next = next.copyWith(
        tuya: tuya.copyWith(accessSecret: previous.tuya.accessSecret),
      );
    }
    // Préserve les clés locales Tuya si le portail renvoie le masque.
    if (previous.devices.isNotEmpty) {
      final prevById = {
        for (final d in previous.devices)
          if (d.id.trim().isNotEmpty) d.id: d,
      };
      final merged = next.devices.map((d) {
        final prev = prevById[d.id];
        if (prev == null) return d;
        final key = (d.tuyaLocalKey ?? '').trim();
        if (key.isEmpty || key.startsWith('••')) {
          final prevKey = (prev.tuyaLocalKey ?? '').trim();
          if (prevKey.isNotEmpty) {
            return d.copyWith(tuyaLocalKey: prevKey);
          }
        }
        return d;
      }).toList();
      next = next.copyWith(devices: merged);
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
    int? blackoutWeekendStartHour,
    int? blackoutWeekendStartMinute,
    int? blackoutWeekendEndHour,
    int? blackoutWeekendEndMinute,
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
    bool? showMusic,
    bool? showWeather,
    bool? showCalendar,
    bool? showHome,
    bool? showClockSeconds,
    bool? briefEnabled,
    bool? autoShowMorningBrief,
    bool? restShowClimate,
    bool? restShowWeather,
    bool? restShowNextEvent,
    bool? restShowSnow,
    String? restMode,
    double? nightDimBrightness,
    double? dndBrightness,
    double? dayBrightness,
    int? dataRefreshMinutes,
    int? deviceSyncMinutes,
    int? climateRefreshMinutes,
    int? musicPollSeconds,
    int? blackoutPeekSeconds,
    String? alertEmail,
    String? smtpHost,
    int? smtpPort,
    String? smtpUser,
    String? smtpPassword,
    String? smtpFrom,
    String? wallpaperId,
    String? ntfyServer,
    String? ntfyTopic,
    String? ntfyToken,
    bool? ntfyListen,
    List<AnnouncementPreset>? announcements,
    List<MonitoredService>? monitoredServices,
    int? serviceProbeSeconds,
    List<MenuPageEntry>? menuPages,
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
      blackoutWeekendStartHour:
          blackoutWeekendStartHour ?? this.blackoutWeekendStartHour,
      blackoutWeekendStartMinute:
          blackoutWeekendStartMinute ?? this.blackoutWeekendStartMinute,
      blackoutWeekendEndHour:
          blackoutWeekendEndHour ?? this.blackoutWeekendEndHour,
      blackoutWeekendEndMinute:
          blackoutWeekendEndMinute ?? this.blackoutWeekendEndMinute,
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
      showMusic: showMusic ?? this.showMusic,
      showWeather: showWeather ?? this.showWeather,
      showCalendar: showCalendar ?? this.showCalendar,
      showHome: showHome ?? this.showHome,
      showClockSeconds: showClockSeconds ?? this.showClockSeconds,
      briefEnabled: briefEnabled ?? this.briefEnabled,
      autoShowMorningBrief:
          autoShowMorningBrief ?? this.autoShowMorningBrief,
      restShowClimate: restShowClimate ?? this.restShowClimate,
      restShowWeather: restShowWeather ?? this.restShowWeather,
      restShowNextEvent: restShowNextEvent ?? this.restShowNextEvent,
      restShowSnow: restShowSnow ?? this.restShowSnow,
      restMode: 'classic',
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
      alertEmail: alertEmail ?? this.alertEmail,
      smtpHost: smtpHost ?? this.smtpHost,
      smtpPort: smtpPort ?? this.smtpPort,
      smtpUser: smtpUser ?? this.smtpUser,
      smtpPassword: smtpPassword ?? this.smtpPassword,
      smtpFrom: smtpFrom ?? this.smtpFrom,
      wallpaperId: wallpaperId ?? this.wallpaperId,
      ntfyServer: ntfyServer ?? this.ntfyServer,
      ntfyTopic: ntfyTopic ?? this.ntfyTopic,
      ntfyToken: ntfyToken ?? this.ntfyToken,
      ntfyListen: ntfyListen ?? this.ntfyListen,
      announcements: announcements ?? this.announcements,
      monitoredServices: monitoredServices ?? this.monitoredServices,
      serviceProbeSeconds:
          serviceProbeSeconds ?? this.serviceProbeSeconds,
      menuPages: menuPages ?? this.menuPages,
    );
  }

  static const defaultMenuPages = <MenuPageEntry>[
    MenuPageEntry(id: 'home', enabled: true),
    MenuPageEntry(id: 'agenda', enabled: true),
    MenuPageEntry(id: 'weather', enabled: true),
    MenuPageEntry(id: 'music', enabled: true),
    MenuPageEntry(id: 'sports', enabled: true),
    MenuPageEntry(id: 'nala', enabled: true),
    MenuPageEntry(id: 'announce', enabled: true),
    MenuPageEntry(id: 'services', enabled: true),
    MenuPageEntry(id: 'printer', enabled: true),
  ];

  static List<MenuPageEntry> _parseMenuPages(dynamic raw) {
    final defaults = List<MenuPageEntry>.from(defaultMenuPages);
    if (raw is! List || raw.isEmpty) return defaults;
    final seen = <String>{};
    final out = <MenuPageEntry>[];
    for (final item in raw) {
      if (item is! Map) continue;
      final parsed = MenuPageEntry.fromJson(Map<String, dynamic>.from(item));
      if (parsed == null || seen.contains(parsed.id)) continue;
      seen.add(parsed.id);
      out.add(parsed);
    }
    // Complète les pages manquantes (nouvelles versions).
    for (final d in defaults) {
      if (!seen.contains(d.id)) out.add(d);
    }
    // Accueil toujours en premier et activé.
    out.removeWhere((p) => p.id == 'home');
    out.insert(0, const MenuPageEntry(id: 'home', enabled: true));
    return out;
  }

  /// Pages affichées dans le rail (ordre portail, hors pages désactivées).
  List<MenuPageEntry> get enabledMenuPages =>
      menuPages.where((p) => p.enabled || p.id == 'home').toList();
}

/// Entrée du menu mural (portail : ordre + on/off).
class MenuPageEntry {
  const MenuPageEntry({required this.id, this.enabled = true});

  final String id;
  final bool enabled;

  static MenuPageEntry? fromJson(Map<String, dynamic> json) {
    final id = '${json['id'] ?? ''}'.trim().toLowerCase();
    const allowed = {
      'home',
      'agenda',
      'weather',
      'music',
      'sports',
      'nala',
      'announce',
      'services',
      'printer',
    };
    if (!allowed.contains(id)) return null;
    return MenuPageEntry(
      id: id,
      enabled: id == 'home' ? true : json['enabled'] != false,
    );
  }

  Map<String, dynamic> toJson() => {'id': id, 'enabled': enabled};

  String get label => switch (id) {
        'home' => 'Accueil',
        'agenda' => 'Agenda',
        'weather' => 'Météo',
        'music' => 'Musique',
        'sports' => 'Sports',
        'nala' => 'Nala',
        'announce' => 'Annonces',
        'services' => 'Services',
        'printer' => 'Imprimante 3D',
        _ => id,
      };
}

/// Service LAN surveillé (HTTP) depuis le mural / portail.
class MonitoredService {
  const MonitoredService({
    required this.id,
    required this.name,
    required this.url,
    this.enabled = true,
    this.icon = 'dns',
    this.description = '',
  });

  final String id;
  final String name;
  final String url;
  final bool enabled;

  /// Clé Material (ex. document_scanner, security, dns).
  final String icon;

  /// Court texte affiché sur la carte moniteur.
  final String description;

  static MonitoredService? fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as String? ?? '').trim();
    final name = (json['name'] as String? ?? '').trim();
    final url = (json['url'] as String? ?? '').trim();
    if (id.isEmpty || name.isEmpty || url.isEmpty) return null;
    return MonitoredService(
      id: id,
      name: name,
      url: url,
      enabled: json['enabled'] != false,
      icon: (json['icon'] as String? ?? '').trim().isEmpty
          ? _guessIcon(id, name)
          : (json['icon'] as String).trim(),
      description: (json['description'] as String? ?? '').trim().isEmpty
          ? _guessDescription(id, name)
          : (json['description'] as String).trim(),
    );
  }

  static String _guessIcon(String id, String name) {
    final blob = '$id $name'.toLowerCase();
    if (blob.contains('scan') || blob.contains('mail') || blob.contains('print')) {
      return 'document_scanner';
    }
    if (blob.contains('adguard') ||
        blob.contains('dns') ||
        blob.contains('pihole') ||
        blob.contains('guard')) {
      return 'security';
    }
    if (blob.contains('nas') || blob.contains('syno') || blob.contains('file')) {
      return 'storage';
    }
    if (blob.contains('ha') || blob.contains('home')) return 'home';
    return 'dns';
  }

  static String _guessDescription(String id, String name) {
    final blob = '$id $name'.toLowerCase();
    if (blob.contains('scan') || blob.contains('mail')) {
      return 'Envoie les scans de l’imprimante vers la messagerie.';
    }
    if (blob.contains('adguard') || blob.contains('pihole')) {
      return 'Filtrage DNS / blocage des pubs sur le réseau.';
    }
    if (blob.contains('nas') || blob.contains('syno')) {
      return 'Stockage et services du NAS.';
    }
    return 'Service interne du réseau salon.';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'url': url,
        'enabled': enabled,
        'icon': icon,
        'description': description,
      };
}

/// Annonce préenregistrée (mural → ntfy).
class AnnouncementPreset {
  const AnnouncementPreset({
    required this.id,
    required this.title,
    required this.body,
    this.icon = 'campaign',
  });

  final String id;
  final String title;
  final String body;
  /// Clé icône Material (ex. restaurant, school).
  final String icon;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'body': body,
        'icon': icon,
      };

  static AnnouncementPreset? fromJson(Map<String, dynamic> json) {
    final id = (json['id']?.toString() ?? '').trim();
    final title = (json['title']?.toString() ?? '').trim();
    final body = (json['body']?.toString() ?? '').trim();
    if (id.isEmpty || title.isEmpty) return null;
    return AnnouncementPreset(
      id: id,
      title: title,
      body: body.isEmpty ? title : body,
      icon: (json['icon']?.toString() ?? 'campaign').trim().isEmpty
          ? 'campaign'
          : (json['icon']?.toString() ?? 'campaign').trim(),
    );
  }
}

/// Un agenda iCal : [name] (portail) est affiché sur le mural.
class CalendarSource {
  const CalendarSource({
    required this.id,
    required this.name,
    required this.label,
    required this.url,
  });

  final String id;
  final String name;

  /// Étiquette technique héritée (jamais affichée) — l'UI utilise [name].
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
    this.precipProb = 0,
    this.windKmh = 0,
  });

  final DateTime time;
  final int code;
  final double temperature;
  final double precipMm;
  /// Probabilité de précipitation 0–100.
  final double precipProb;
  final double windKmh;
}

class WeatherSnapshot {
  const WeatherSnapshot({
    required this.temperature,
    required this.code,
    required this.windKmh,
    required this.maxTemp,
    required this.minTemp,
    this.humidity,
    this.precipProb,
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
  /// Probabilité de précipitation actuelle (0–100), si connue.
  final double? precipProb;
  final int? tomorrowCode;
  final double? tomorrowMax;
  final double? tomorrowMin;
  final List<WeatherDay> days;
  /// Prochaines heures (typiquement 24).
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
    this.end,
    this.allDay = false,
    this.label = 'perso',
    this.calendarName = '',
    this.location = '',
    this.description = '',
    this.uid = '',
    this.status = '',
    this.url = '',
    this.organizer = '',
    this.categories = '',
    this.geoLat,
    this.geoLon,
  });

  final DateTime start;
  final DateTime? end;
  final String title;
  final bool allDay;
  final String label;
  final String calendarName;
  final String location;
  final String description;
  final String uid;
  final String status;
  final String url;
  final String organizer;
  final String categories;
  final double? geoLat;
  final double? geoLon;

  bool get hasLocation =>
      location.trim().isNotEmpty || (geoLat != null && geoLon != null);

  CalendarEvent copyWith({
    DateTime? start,
    DateTime? end,
    String? title,
    bool? allDay,
    String? label,
    String? calendarName,
    String? location,
    String? description,
    String? uid,
    String? status,
    String? url,
    String? organizer,
    String? categories,
    double? geoLat,
    double? geoLon,
  }) {
    return CalendarEvent(
      start: start ?? this.start,
      end: end ?? this.end,
      title: title ?? this.title,
      allDay: allDay ?? this.allDay,
      label: label ?? this.label,
      calendarName: calendarName ?? this.calendarName,
      location: location ?? this.location,
      description: description ?? this.description,
      uid: uid ?? this.uid,
      status: status ?? this.status,
      url: url ?? this.url,
      organizer: organizer ?? this.organizer,
      categories: categories ?? this.categories,
      geoLat: geoLat ?? this.geoLat,
      geoLon: geoLon ?? this.geoLon,
    );
  }
}

/// Phase d’un match LS (pour animations début / mi-temps / fin).
enum LsMatchPhase { pre, firstHalf, halfTime, secondHalf, finished }

/// Match du FC Lausanne-Sport (API Aico).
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
    this.lastOwnScorer,
    this.goalEvents = const [],
    this.cardEvents = const [],
    this.substitutionEvents = const [],
    this.firstHalfStartTime,
    this.firstHalfEndTime,
    this.secondHalfStartTime,
    this.secondHalfEndTime,
    this.officialClock = '',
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
  /// Dernier buteur LS (si goalEvents dispo dans l’API).
  final String? lastOwnScorer;
  final List<LsGoalEvent> goalEvents;
  final List<LsCardEvent> cardEvents;
  final List<LsSubEvent> substitutionEvents;
  final DateTime? firstHalfStartTime;
  final DateTime? firstHalfEndTime;
  final DateTime? secondHalfStartTime;
  final DateTime? secondHalfEndTime;
  /// Chrono officiel (ESPN / feed fiable), ex. `67'` ou `45'+2'`.
  final String officialClock;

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

  bool get isFinished {
    final s = status.toUpperCase();
    if (s.contains('FINISHED') ||
        s.contains('ENDED') ||
        s.contains('AWARDED') ||
        s.contains('AFTER PEN') ||
        s.contains('AET')) {
      return true;
    }
    // Score présent + coup d’envoi passé depuis >2h30 → considéré terminé
    // (secours si le statut API reste ambigu).
    if (hasScore && !isLive) {
      final endGuess = date.add(const Duration(hours: 2, minutes: 30));
      if (DateTime.now().isAfter(endGuess)) return true;
    }
    return false;
  }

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

  /// Chrono live (ex. `67'`, `MT`) pour le bandeau veille.
  String get liveClockLabel {
    if (!isLive) return '';
    final official = officialClock.trim();
    if (official.isNotEmpty) return official;
    // Secours Aico (horodatages de mi-temps) si ESPN indisponible.
    switch (phase) {
      case LsMatchPhase.halfTime:
        return 'MT';
      case LsMatchPhase.firstHalf:
        final start = firstHalfStartTime ?? date;
        final min = DateTime.now().difference(start).inMinutes.clamp(0, 45);
        return "$min'";
      case LsMatchPhase.secondHalf:
        final start = secondHalfStartTime;
        if (start == null) return '2e';
        final min =
            (45 + DateTime.now().difference(start).inMinutes).clamp(45, 95);
        return "$min'";
      case LsMatchPhase.finished:
        return '';
      case LsMatchPhase.pre:
        return 'EN DIRECT';
    }
  }

  /// Phase dérivée des horodatages Aico (+ statut en secours).
  LsMatchPhase get phase {
    if (isFinished || secondHalfEndTime != null) {
      return LsMatchPhase.finished;
    }
    if (secondHalfStartTime != null) return LsMatchPhase.secondHalf;
    if (firstHalfEndTime != null) return LsMatchPhase.halfTime;
    if (firstHalfStartTime != null) return LsMatchPhase.firstHalf;
    if (isLive) return LsMatchPhase.firstHalf;
    return LsMatchPhase.pre;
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
    String? homeLogoUrl,
    String? awayLogoUrl,
    String? lastOwnScorer,
    bool clearLastOwnScorer = false,
    List<LsGoalEvent>? goalEvents,
    List<LsCardEvent>? cardEvents,
    List<LsSubEvent>? substitutionEvents,
    DateTime? firstHalfStartTime,
    DateTime? firstHalfEndTime,
    DateTime? secondHalfStartTime,
    DateTime? secondHalfEndTime,
    bool clearFirstHalfStartTime = false,
    bool clearFirstHalfEndTime = false,
    bool clearSecondHalfStartTime = false,
    bool clearSecondHalfEndTime = false,
    String? officialClock,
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
      homeLogoUrl: homeLogoUrl ?? this.homeLogoUrl,
      awayLogoUrl: awayLogoUrl ?? this.awayLogoUrl,
      lastOwnScorer:
          clearLastOwnScorer ? null : (lastOwnScorer ?? this.lastOwnScorer),
      goalEvents: goalEvents ?? this.goalEvents,
      cardEvents: cardEvents ?? this.cardEvents,
      substitutionEvents: substitutionEvents ?? this.substitutionEvents,
      firstHalfStartTime: clearFirstHalfStartTime
          ? null
          : (firstHalfStartTime ?? this.firstHalfStartTime),
      firstHalfEndTime: clearFirstHalfEndTime
          ? null
          : (firstHalfEndTime ?? this.firstHalfEndTime),
      secondHalfStartTime: clearSecondHalfStartTime
          ? null
          : (secondHalfStartTime ?? this.secondHalfStartTime),
      secondHalfEndTime: clearSecondHalfEndTime
          ? null
          : (secondHalfEndTime ?? this.secondHalfEndTime),
      officialClock: officialClock ?? this.officialClock,
    );
  }
}

/// But LS (API Aico soccerMatchDetail.goalEvents).
class LsGoalEvent {
  const LsGoalEvent({
    required this.id,
    required this.minute,
    required this.scorerName,
    required this.teamName,
    required this.isHomeClub,
    this.type = 'G',
    this.assistName = '',
    this.homeScore,
    this.awayScore,
    this.isCancelled = false,
  });

  final String id;
  final String minute;
  final String scorerName;
  final String teamName;
  final bool isHomeClub;
  final String type;
  final String assistName;
  final int? homeScore;
  final int? awayScore;
  final bool isCancelled;

  bool get isOwnGoal => type.toUpperCase() == 'OG';
  String get kindLabel => isOwnGoal ? 'CSC' : 'BUT';
  String get scoreLabel {
    if (homeScore == null || awayScore == null) return '';
    return '$homeScore – $awayScore';
  }
}

/// Carton LS (API Aico soccerMatchDetail.cardEvents).
class LsCardEvent {
  const LsCardEvent({
    required this.id,
    required this.minute,
    required this.type,
    required this.playerName,
    required this.teamName,
    required this.isHomeClub,
    this.reason = '',
    this.isCancelled = false,
  });

  final String id;
  final String minute;
  /// `YC` jaune, `Y2C` 2e jaune, `RC` rouge.
  final String type;
  final String playerName;
  final String teamName;
  final bool isHomeClub;
  final String reason;
  final bool isCancelled;

  bool get isYellow => type.toUpperCase() == 'YC';
  bool get isSecondYellow => type.toUpperCase() == 'Y2C';
  bool get isRed =>
      type.toUpperCase() == 'RC' || type.toUpperCase() == 'Y2C';

  String get kindLabel {
    final t = type.toUpperCase();
    if (t == 'RC') return 'CARTON ROUGE';
    if (t == 'Y2C') return '2ᵉ JAUNE → ROUGE';
    return 'CARTON JAUNE';
  }
}

/// Changement LS (API Aico soccerMatchDetail.substitutionEvents).
class LsSubEvent {
  const LsSubEvent({
    required this.id,
    required this.minute,
    required this.playerOn,
    required this.playerOff,
    required this.teamName,
    required this.isHomeClub,
    this.reason = '',
  });

  final String id;
  final String minute;
  final String playerOn;
  final String playerOff;
  final String teamName;
  final bool isHomeClub;
  final String reason;
}


/// Action ticker hockey (NL games/{id} → actions).
class HockeyTickerEvent {
  const HockeyTickerEvent({
    required this.kind,
    required this.timeSec,
    required this.playerName,
    required this.isHome,
    this.period = 0,
    this.foulMinutes = 0,
    this.assistName = '',
    this.homeScore,
    this.awayScore,
  });

  /// `goal` | `foul` | `out`
  final String kind;
  final int timeSec;
  final String playerName;
  final bool isHome;
  final int period;
  final int foulMinutes;
  final String assistName;
  final int? homeScore;
  final int? awayScore;

  String get clockLabel {
    final m = timeSec ~/ 60;
    final s = timeSec % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  String get kindLabel => switch (kind) {
        'goal' => 'BUT',
        'foul' => foulMinutes > 0 ? 'PENALITÉ ${foulMinutes}\'' : 'PENALITÉ',
        'out' => 'SORTIE',
        _ => kind.toUpperCase(),
      };

  String get scoreLabel {
    if (homeScore == null || awayScore == null) return '';
    return '$homeScore – $awayScore';
  }
}

/// Match de hockey (National League / CHL) du HC Fribourg-Gottéron.
class HockeyMatch {
  const HockeyMatch({
    required this.date,
    required this.homeName,
    required this.awayName,
    required this.homeShort,
    required this.awayShort,
    this.id,
    this.status = 'beforeStartOfPlay',
    this.homeScore,
    this.awayScore,
    this.isOvertime = false,
    this.isShootout = false,
    this.isExhibition = false,
    this.arena = '',
    this.homeLogoUrl = '',
    this.awayLogoUrl = '',
    this.competition = '',
    this.officialPeriod = '',
    this.officialClock = '',
    this.gameTimeMinutes,
  });

  static const frTeamId = '103138';
  /// ID équipe Fribourg sur chl.hockey (externalId).
  static const chlExternalId = '18';

  final String? id;
  final DateTime date;
  final String homeName;
  final String awayName;
  final String homeShort;
  final String awayShort;
  final String status;
  final int? homeScore;
  final int? awayScore;
  final bool isOvertime;
  final bool isShootout;
  final bool isExhibition;
  final String arena;
  final String homeLogoUrl;
  final String awayLogoUrl;
  /// Ex. `CHL`, `NL` — vide = NL historique.
  final String competition;
  /// Période officielle (SIHF / NL), ex. `P2` / `Pause`.
  final String officialPeriod;
  /// Chrono officiel dans la période (si dispo).
  final String officialClock;
  /// Minutes écoulées (NL `gameTime`), pour dériver période/chrono.
  final int? gameTimeMinutes;

  bool get isChl {
    final c = competition.toLowerCase();
    return c.contains('chl') || c.contains('champions');
  }

  bool get isFinished {
    final s = status.toLowerCase().trim();
    return s == 'finished' ||
        s == 'final' ||
        s == 'ended' ||
        s.contains('fulltime') ||
        s.contains('full-time') ||
        s.contains('complete');
  }

  bool get isUpcoming {
    final s = status.toLowerCase().trim();
    return s == 'beforestartofplay' ||
        s == 'not-started' ||
        s == 'notstarted' ||
        s == 'scheduled' ||
        s == 'fixture';
  }

  /// Comme LS : ne pas se fier à un booléen API ambigu — statut + heuristique.
  bool get isLive {
    if (isFinished || isUpcoming) return false;
    final s = status.toLowerCase().trim();
    if (s.contains('live') ||
        s.contains('progress') ||
        s.contains('period') ||
        s.contains('running') ||
        s.contains('third') ||
        s.contains('intermission') ||
        s == 'playing' ||
        s == 'started' ||
        s == 'ongoing') {
      return true;
    }
    // Statut inconnu : score déjà là et coup d’envoi récent → en cours.
    if (hasScore) {
      final elapsed = DateTime.now().difference(date);
      if (!elapsed.isNegative && elapsed < const Duration(hours: 3)) {
        return true;
      }
    }
    // Ni terminé ni à venir → traité comme live (périodes NL/CHL).
    return true;
  }

  bool get hasScore => homeScore != null && awayScore != null;

  bool get isToday {
    final now = DateTime.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }

  bool get isHome {
    final n = homeName.toLowerCase();
    return n.contains('gottéron') ||
        n.contains('gotteron') ||
        n.contains('fribourg') ||
        homeShort.toUpperCase() == 'FRI' ||
        homeShort.toUpperCase() == 'HCFG';
  }

  String get opponentName => isHome ? awayName : homeName;
  String get opponentShort => isHome ? awayShort : homeShort;

  String get kickoff =>
      '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

  String get scoreLabel {
    if (!hasScore) return '–';
    final suffix = isShootout ? ' tab' : (isOvertime ? ' pr.' : '');
    return '$homeScore – $awayScore$suffix';
  }

  /// Période live : `P1` / `P2` / `P3` / `Pause` / `PR`.
  String get livePeriodLabel {
    if (!isLive) return '';
    final official = officialPeriod.trim();
    if (official.isNotEmpty) return official;

    final s = status.toLowerCase();
    final m = RegExp(r'(?:period|période|p)\s*([1-3])').firstMatch(s);
    if (m != null) return 'P${m.group(1)}';
    if (s.contains('intermission') ||
        s.contains('pause') ||
        s.contains('break') ||
        s.contains('drittelpause')) {
      return 'Pause';
    }
    if (isOvertime || s.contains('overtime') || s.contains('prolong')) {
      return 'PR';
    }
    if (isShootout || s.contains('shootout') || s.contains('fusillade')) {
      return 'TAB';
    }

    final gt = gameTimeMinutes;
    if (gt != null) {
      if (gt > 60) return isOvertime ? 'PR' : 'P3';
      if (gt >= 60) return isOvertime ? 'PR' : 'P3';
      if (gt == 20 || gt == 40) return 'Pause';
      if (gt < 20) return 'P1';
      if (gt < 40) return 'P2';
      return 'P3';
    }
    // Pas d’invention murale : période inconnue.
    return '';
  }

  /// Minutes restantes dans la période (ex. `19'`), via NL gameTime.
  String get liveClockLabel {
    if (!isLive) return '';
    final official = officialClock.trim();
    if (official.isNotEmpty) return official;
    final period = livePeriodLabel;
    if (period == 'Pause' || period == 'TAB') return '';

    final gt = gameTimeMinutes;
    if (gt == null) return '';
    if (gt == 20 || gt == 40 || gt == 60) return '';

    if (isOvertime || gt > 60 || period == 'PR') {
      final otElapsed = gt > 60 ? gt - 60 : 0;
      final rem = (5 - otElapsed).clamp(0, 5);
      return "$rem' restant";
    }
    final elapsedInPeriod = gt % 20;
    final rem = (20 - elapsedInPeriod).clamp(0, 20);
    return "$rem' restant";
  }

  HockeyMatch copyWith({
    String? status,
    int? homeScore,
    int? awayScore,
    bool? isOvertime,
    bool? isShootout,
    String? officialPeriod,
    String? officialClock,
    int? gameTimeMinutes,
  }) {
    return HockeyMatch(
      id: id,
      date: date,
      homeName: homeName,
      awayName: awayName,
      homeShort: homeShort,
      awayShort: awayShort,
      status: status ?? this.status,
      homeScore: homeScore ?? this.homeScore,
      awayScore: awayScore ?? this.awayScore,
      isOvertime: isOvertime ?? this.isOvertime,
      isShootout: isShootout ?? this.isShootout,
      isExhibition: isExhibition,
      arena: arena,
      homeLogoUrl: homeLogoUrl,
      awayLogoUrl: awayLogoUrl,
      competition: competition,
      officialPeriod: officialPeriod ?? this.officialPeriod,
      officialClock: officialClock ?? this.officialClock,
      gameTimeMinutes: gameTimeMinutes ?? this.gameTimeMinutes,
    );
  }
}

/// Ligne du classement National League.
class NlStandingRow {
  const NlStandingRow({
    required this.rank,
    required this.teamId,
    required this.name,
    required this.shortName,
    required this.gamesPlayed,
    required this.points,
    required this.goalDiff,
    this.isLive = false,
    this.isLausanne = false,
  });

  final int rank;
  final String teamId;
  final String name;
  final String shortName;
  final int gamesPlayed;
  final int points;
  final int goalDiff;
  final bool isLive;

  /// Ligne Lausanne-Sport (classement Super League).
  final bool isLausanne;

  bool get isFribourg =>
      teamId == HockeyMatch.frTeamId ||
      name.toLowerCase().contains('gottéron') ||
      name.toLowerCase().contains('gotteron');

  /// Équipe à mettre en avant dans le tableau (Gottéron ou Lausanne).
  bool get isHighlight => isFribourg || isLausanne;
}

/// Résultat / dossard d’une course de ski alpin.
class AlpineSkiResult {
  const AlpineSkiResult({
    required this.rank,
    required this.name,
    required this.nation,
    this.time = '',
    this.gap = '',
  });

  final int rank;
  final String name;
  final String nation;
  final String time;
  final String gap;
}

/// Course de ski alpin (Coupe du monde FIS).
class AlpineSkiRace {
  const AlpineSkiRace({
    required this.raceId,
    required this.eventId,
    required this.date,
    required this.place,
    required this.nation,
    required this.discipline,
    required this.gender,
    required this.category,
    this.startTime = '',
    this.status = '',
    this.runLabel = '',
    this.isLive = false,
    this.isCancelled = false,
    this.isFinished = false,
    this.results = const [],
    this.startUtc,
    this.endUtc,
    this.run2Time = '',
  });

  final String raceId;
  final String eventId;
  final DateTime date;
  final String place;
  final String nation;
  final String discipline;
  final String gender;
  final String category;
  final String startTime;
  final String status;
  final String runLabel;
  final bool isLive;
  final bool isCancelled;
  final bool isFinished;
  final List<AlpineSkiResult> results;
  final DateTime? startUtc;
  final DateTime? endUtc;
  final String run2Time;

  bool get isToday {
    final now = DateTime.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }

  String get genderShort {
    final g = gender.toUpperCase();
    if (g.startsWith('W') || g == 'F' || g.contains('WOMEN') || g.contains('DAME')) {
      return 'F';
    }
    return 'H';
  }

  String get disciplineShort {
    final d = discipline.toLowerCase();
    if (d.contains('giant') || d == 'gs') return 'GS';
    if (d.contains('super')) return 'SG';
    if (d.contains('downhill') || d == 'dh') return 'DH';
    if (d.contains('parallel')) return 'PAR';
    if (d.contains('combin')) return 'AC';
    if (d.contains('slalom') || d == 'sl') return 'SL';
    return discipline;
  }

  String get disciplineLabel {
    switch (disciplineShort) {
      case 'DH':
        return 'Descente';
      case 'SG':
        return 'Super-G';
      case 'GS':
        return 'Géant';
      case 'SL':
        return 'Slalom';
      case 'AC':
        return 'Combiné';
      case 'PAR':
        return 'Parallèle';
      default:
        return discipline;
    }
  }

  String get titleLabel => '$place · $disciplineShort $genderShort';

  String get statusLabel {
    if (isCancelled) return 'ANNULÉ';
    if (isLive) {
      final run = runLabel.trim();
      return run.isEmpty ? 'EN COURS' : 'EN COURS · $run';
    }
    if (isFinished) {
      if (results.isNotEmpty) {
        final w = results.first;
        return '1. ${w.name}';
      }
      return 'TERMINÉ';
    }
    return startTime.isEmpty ? 'À VENIR' : startTime;
  }

  AlpineSkiRace copyWith({
    String? status,
    String? runLabel,
    bool? isLive,
    bool? isCancelled,
    bool? isFinished,
    List<AlpineSkiResult>? results,
    String? startTime,
    DateTime? startUtc,
    DateTime? endUtc,
    String? run2Time,
  }) {
    return AlpineSkiRace(
      raceId: raceId,
      eventId: eventId,
      date: date,
      place: place,
      nation: nation,
      discipline: discipline,
      gender: gender,
      category: category,
      startTime: startTime ?? this.startTime,
      status: status ?? this.status,
      runLabel: runLabel ?? this.runLabel,
      isLive: isLive ?? this.isLive,
      isCancelled: isCancelled ?? this.isCancelled,
      isFinished: isFinished ?? this.isFinished,
      results: results ?? this.results,
      startUtc: startUtc ?? this.startUtc,
      endUtc: endUtc ?? this.endUtc,
      run2Time: run2Time ?? this.run2Time,
    );
  }

  factory AlpineSkiRace.demoLive() {
    final now = DateTime.now();
    return AlpineSkiRace(
      raceId: 'demo-ski-live',
      eventId: 'demo',
      date: DateTime(now.year, now.month, now.day),
      place: 'Alta Badia',
      nation: 'ITA',
      discipline: 'Giant Slalom',
      gender: 'M',
      category: 'WC',
      startTime: '10:30',
      run2Time: '14:00',
      status: 'live',
      runLabel: '2e manche',
      isLive: true,
      results: const [
        AlpineSkiResult(rank: 1, name: 'Loïc MEILLARD', nation: 'SUI', time: '1:48.21'),
        AlpineSkiResult(rank: 2, name: 'Marco ODERMATT', nation: 'SUI', gap: '+0.18'),
        AlpineSkiResult(rank: 3, name: 'Lucas PINHEIRO', nation: 'NOR', gap: '+0.31'),
      ],
    );
  }
}
