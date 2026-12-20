import 'package:flutter/foundation.dart';

import '../models.dart';
import 'nest_music_service.dart';
import 'system_health.dart';

enum PendingActionDecision { pending, approved, denied }

class PendingRemoteAction {
  PendingRemoteAction({
    required this.id,
    required this.type,
    required this.label,
    required this.createdAt,
    required this.expiresAt,
    this.decision = PendingActionDecision.pending,
    this.payload = const {},
  });

  final String id;
  final String type;
  final String label;
  final DateTime createdAt;
  final DateTime expiresAt;
  final Map<String, dynamic> payload;
  PendingActionDecision decision;

  bool get isExpired => DateTime.now().isAfter(expiresAt);

  Map<String, dynamic>? toJsonIfActive() {
    if (decision != PendingActionDecision.pending || isExpired) return null;
    return {
      'id': id,
      'type': type,
      'label': label,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'expiresAt': expiresAt.toUtc().toIso8601String(),
      if (payload.isNotEmpty) 'payload': payload,
    };
  }
}

/// Pont entre l'écran mural (Dashboard) et l'AdminServer / app téléphone.
class RuntimeController extends ChangeNotifier {
  bool resting = false;
  bool doNotDisturb = false;
  double brightness = 1.0;
  bool backlightAvailable = false;
  bool blackout = false;
  String presencePlace = '';
  String presenceUpdatedAt = '';
  String presenceMode = 'live';
  NestPlayback? playback;
  bool musicBusy = false;
  double? roomTemperature;
  double? roomHumidity;
  String? roomTempError;
  String? roomBatteryState;
  int? roomBatteryPercent;
  String? roomBatteryAlert;
  SystemHealth? health;
  List<RuntimeDeviceSnapshot> devices = const [];
  List<Map<String, dynamic>> services = const [];
  bool servicesHasDown = false;
  String? servicesSummary;
  PendingRemoteAction? pendingAction;

  Object? _owner;

  Future<void> Function(double ratio)? _setBrightness;
  Future<void> Function(bool on)? _setResting;
  Future<void> Function(bool on)? _setDnd;
  Future<void> Function()? _powerOff;
  Future<void> Function()? _reboot;
  Future<void> Function()? _restartApp;
  Future<void> Function(String id, bool on)? _setDevice;
  Future<void> Function()? _musicPlayToggle;
  Future<void> Function()? _musicNext;
  Future<void> Function()? _musicPrevious;
  Future<void> Function()? _musicStart;
  Future<void> Function()? _musicStop;
  Future<void> Function(double ratio)? _musicVolume;
  Future<void> Function(String team)? _triggerGoal;
  Future<void> Function(String kind)? _triggerMatchEvent;
  Future<void> Function(String sport)? _triggerSwissLive;
  Future<void> Function(String mode)? _triggerSkiLive;
  Future<void> Function(String slot)? _triggerNalaFeed;
  Future<void> Function()? _triggerDoorbell;
  Future<void> Function(String team)? _triggerLiveTicker;
  Future<void> Function({
    required String title,
    String body,
    String? icon,
    int? priority,
    int? seconds,
  })? _triggerNotify;
  Future<void> Function(Map<String, dynamic> json)? _updateRoombaStatus;

  bool get bound => _owner != null && _setBrightness != null;

  void bind({
    required Object owner,
    required Future<void> Function(double ratio) setBrightness,
    required Future<void> Function(bool on) setResting,
    required Future<void> Function(bool on) setDnd,
    required Future<void> Function() powerOff,
    required Future<void> Function() reboot,
    required Future<void> Function() restartApp,
    required Future<void> Function(String id, bool on) setDevice,
    required Future<void> Function() musicPlayToggle,
    required Future<void> Function() musicNext,
    required Future<void> Function() musicPrevious,
    required Future<void> Function() musicStart,
    required Future<void> Function() musicStop,
    required Future<void> Function(double ratio) musicVolume,
    Future<void> Function(String team)? triggerGoal,
    Future<void> Function(String kind)? triggerMatchEvent,
    Future<void> Function(String sport)? triggerSwissLive,
    Future<void> Function(String mode)? triggerSkiLive,
    Future<void> Function(String slot)? triggerNalaFeed,
    Future<void> Function()? triggerDoorbell,
    Future<void> Function(String team)? triggerLiveTicker,
    Future<void> Function({
      required String title,
      String body,
      String? icon,
      int? priority,
      int? seconds,
    })? triggerNotify,
    Future<void> Function(Map<String, dynamic> json)? updateRoombaStatus,
  }) {
    _owner = owner;
    _setBrightness = setBrightness;
    _setResting = setResting;
    _setDnd = setDnd;
    _powerOff = powerOff;
    _reboot = reboot;
    _restartApp = restartApp;
    _setDevice = setDevice;
    _musicPlayToggle = musicPlayToggle;
    _musicNext = musicNext;
    _musicPrevious = musicPrevious;
    _musicStart = musicStart;
    _musicStop = musicStop;
    _musicVolume = musicVolume;
    _triggerGoal = triggerGoal;
    _triggerMatchEvent = triggerMatchEvent;
    _triggerSwissLive = triggerSwissLive;
    _triggerSkiLive = triggerSkiLive;
    _triggerNalaFeed = triggerNalaFeed;
    _triggerDoorbell = triggerDoorbell;
    _triggerLiveTicker = triggerLiveTicker;
    _triggerNotify = triggerNotify;
    _updateRoombaStatus = updateRoombaStatus;
  }

  /// N'efface les handlers que si [owner] est toujours le binder actuel
  /// (évite qu'un ancien Dashboard dispose() casse le nouveau).
  void unbind(Object owner) {
    if (!identical(_owner, owner)) return;
    _owner = null;
    _setBrightness = null;
    _setResting = null;
    _setDnd = null;
    _powerOff = null;
    _reboot = null;
    _restartApp = null;
    _setDevice = null;
    _musicPlayToggle = null;
    _musicNext = null;
    _musicPrevious = null;
    _musicStart = null;
    _musicStop = null;
    _musicVolume = null;
    _triggerGoal = null;
    _triggerMatchEvent = null;
    _triggerSwissLive = null;
    _triggerSkiLive = null;
    _triggerNalaFeed = null;
    _triggerDoorbell = null;
    _triggerLiveTicker = null;
    _triggerNotify = null;
    _updateRoombaStatus = null;
  }

  void publish({
    bool? resting,
    bool? doNotDisturb,
    double? brightness,
    bool? backlightAvailable,
    bool? blackout,
    String? presencePlace,
    String? presenceUpdatedAt,
    String? presenceMode,
    NestPlayback? playback,
    bool clearPlayback = false,
    bool? musicBusy,
    double? roomTemperature,
    double? roomHumidity,
    String? roomTempError,
    bool clearRoomTempError = false,
    String? roomBatteryState,
    int? roomBatteryPercent,
    String? roomBatteryAlert,
    bool clearRoomBatteryAlert = false,
    SystemHealth? health,
    List<RuntimeDeviceSnapshot>? devices,
    List<Map<String, dynamic>>? services,
    bool? servicesHasDown,
    String? servicesSummary,
    bool clearServicesSummary = false,
  }) {
    var changed = false;
    void setField(bool condition, void Function() apply) {
      if (!condition) return;
      apply();
      changed = true;
    }

    setField(resting != null && resting != this.resting, () {
      this.resting = resting!;
    });
    setField(doNotDisturb != null && doNotDisturb != this.doNotDisturb, () {
      this.doNotDisturb = doNotDisturb!;
    });
    setField(brightness != null && brightness != this.brightness, () {
      this.brightness = brightness!;
    });
    setField(
      backlightAvailable != null &&
          backlightAvailable != this.backlightAvailable,
      () {
        this.backlightAvailable = backlightAvailable!;
      },
    );
    setField(blackout != null && blackout != this.blackout, () {
      this.blackout = blackout!;
    });
    setField(
      presencePlace != null && presencePlace != this.presencePlace,
      () {
        this.presencePlace = presencePlace!;
      },
    );
    setField(
      presenceUpdatedAt != null && presenceUpdatedAt != this.presenceUpdatedAt,
      () {
        this.presenceUpdatedAt = presenceUpdatedAt!;
      },
    );
    setField(
      presenceMode != null && presenceMode != this.presenceMode,
      () {
        this.presenceMode = presenceMode!;
      },
    );
    setField(clearPlayback || playback != null, () {
      this.playback = clearPlayback ? null : playback;
    });
    setField(musicBusy != null && musicBusy != this.musicBusy, () {
      this.musicBusy = musicBusy!;
    });
    setField(
      roomTemperature != null && roomTemperature != this.roomTemperature,
      () {
        this.roomTemperature = roomTemperature;
      },
    );
    setField(roomHumidity != null && roomHumidity != this.roomHumidity, () {
      this.roomHumidity = roomHumidity;
    });
    setField(clearRoomTempError || roomTempError != null, () {
      this.roomTempError = clearRoomTempError ? null : roomTempError;
    });
    setField(
      roomBatteryState != null && roomBatteryState != this.roomBatteryState,
      () {
        this.roomBatteryState = roomBatteryState;
      },
    );
    setField(
      roomBatteryPercent != null &&
          roomBatteryPercent != this.roomBatteryPercent,
      () {
        this.roomBatteryPercent = roomBatteryPercent;
      },
    );
    setField(clearRoomBatteryAlert || roomBatteryAlert != null, () {
      this.roomBatteryAlert =
          clearRoomBatteryAlert ? null : roomBatteryAlert;
    });
    setField(health != null, () {
      this.health = health;
    });
    setField(devices != null, () {
      this.devices = devices!;
    });
    setField(services != null, () {
      this.services = services!;
    });
    setField(servicesHasDown != null && servicesHasDown != this.servicesHasDown,
        () {
      this.servicesHasDown = servicesHasDown!;
    });
    setField(clearServicesSummary || servicesSummary != null, () {
      this.servicesSummary =
          clearServicesSummary ? null : servicesSummary;
    });
    if (changed) notifyListeners();
  }

  Future<void> setBrightness(double ratio) async {
    final handler = _setBrightness;
    if (handler == null) throw StateError('Tableau pas encore pret');
    await handler(ratio.clamp(0.05, 1.0));
  }

  Future<void> setResting(bool on) async {
    final handler = _setResting;
    if (handler == null) throw StateError('Tableau pas encore pret');
    await handler(on);
  }

  Future<void> setDnd(bool on) async {
    final handler = _setDnd;
    if (handler == null) throw StateError('Tableau pas encore pret');
    await handler(on);
  }

  Future<void> powerOff() async {
    final handler = _powerOff;
    if (handler == null) throw StateError('Tableau pas encore pret');
    await handler();
  }

  Future<void> reboot() async {
    final handler = _reboot;
    if (handler == null) throw StateError('Tableau pas encore pret');
    await handler();
  }

  Future<void> restartApp() async {
    final handler = _restartApp;
    if (handler == null) throw StateError('Tableau pas encore pret');
    await handler();
  }

  Future<void> setDevice(String id, bool on) async {
    final handler = _setDevice;
    if (handler == null) throw StateError('Tableau pas encore pret');
    await handler(id, on);
  }

  Future<void> musicPlayToggle() async {
    final handler = _musicPlayToggle;
    if (handler == null) throw StateError('Tableau pas encore pret');
    await handler();
  }

  Future<void> musicNext() async {
    final handler = _musicNext;
    if (handler == null) throw StateError('Tableau pas encore pret');
    await handler();
  }

  Future<void> musicPrevious() async {
    final handler = _musicPrevious;
    if (handler == null) throw StateError('Tableau pas encore pret');
    await handler();
  }

  Future<void> musicStart() async {
    final handler = _musicStart;
    if (handler == null) throw StateError('Tableau pas encore pret');
    await handler();
  }

  Future<void> musicStop() async {
    final handler = _musicStop;
    if (handler == null) throw StateError('Tableau pas encore pret');
    await handler();
  }

  Future<void> musicVolume(double ratio) async {
    final handler = _musicVolume;
    if (handler == null) throw StateError('Tableau pas encore pret');
    await handler(ratio.clamp(0.0, 1.0));
  }

  /// Affiche l’animation GOAL. [team] = `ls` | `fribourg`.
  Future<void> triggerGoal(String team) async {
    final handler = _triggerGoal;
    if (handler == null) throw StateError('Tableau pas encore pret');
    await handler(team);
  }

  /// Affiche carton/changement. [kind] = `yellow` | `red` | `sub`.
  Future<void> triggerMatchEvent(String kind) async {
    final handler = _triggerMatchEvent;
    if (handler == null) throw StateError('Tableau pas encore pret');
    await handler(kind);
  }

  /// Démo Nati / Suisse live sur la veille. [sport] = `football` | `hockey` | `clear`.
  Future<void> triggerSwissLive(String sport) async {
    final handler = _triggerSwissLive;
    if (handler == null) throw StateError('Tableau pas encore pret');
    await handler(sport);
  }

  /// Démo ski alpin live sur la veille. [mode] = `live` | `clear`.
  Future<void> triggerSkiLive(String mode) async {
    final handler = _triggerSkiLive;
    if (handler == null) throw StateError('Tableau pas encore pret');
    await handler(mode);
  }

  /// Notif repas Nala. [slot] = `morning` | `evening`.
  Future<void> triggerNalaFeed(String slot) async {
    final handler = _triggerNalaFeed;
    if (handler == null) throw StateError('Tableau pas encore pret');
    await handler(slot);
  }

  /// Aperçu / simulation sonnette → overlay live porte sur le mural.
  Future<void> triggerDoorbell() async {
    final handler = _triggerDoorbell;
    if (handler == null) throw StateError('Tableau pas encore pret');
    await handler();
  }

  /// Popup ticker live. [team] = `ls` | `fribourg`.
  Future<void> triggerLiveTicker(String team) async {
    final handler = _triggerLiveTicker;
    if (handler == null) throw StateError('Tableau pas encore pret');
    await handler(team);
  }

  /// Bandeau notification (veille / mural). HA / scripts → `POST /api/notify`.
  Future<void> triggerNotify({
    required String title,
    String body = '',
    String? icon,
    int? priority,
    int? seconds,
  }) async {
    final handler = _triggerNotify;
    if (handler == null) throw StateError('Tableau pas encore pret');
    await handler(
      title: title,
      body: body,
      icon: icon,
      priority: priority,
      seconds: seconds ?? 10,
    );
  }

  /// Statut Roomba (batterie / bac) → `POST /api/roomba/status`.
  Future<void> updateRoombaStatus(Map<String, dynamic> json) async {
    final handler = _updateRoombaStatus;
    if (handler == null) throw StateError('Tableau pas encore pret');
    await handler(json);
  }

  String requestPendingAction({
    required String type,
    required String label,
    Duration ttl = const Duration(minutes: 2),
    Map<String, dynamic> payload = const {},
  }) {
    final id =
        '${DateTime.now().millisecondsSinceEpoch}-${identityHashCode(this)}';
    pendingAction = PendingRemoteAction(
      id: id,
      type: type,
      label: label,
      createdAt: DateTime.now(),
      expiresAt: DateTime.now().add(ttl),
      payload: payload,
    );
    notifyListeners();
    return id;
  }

  bool approvePendingAction(String id) {
    final p = pendingAction;
    if (p == null || p.id != id || p.isExpired) return false;
    if (p.decision != PendingActionDecision.pending) return false;
    p.decision = PendingActionDecision.approved;
    notifyListeners();
    return true;
  }

  bool denyPendingAction(String id) {
    final p = pendingAction;
    if (p == null || p.id != id || p.isExpired) return false;
    if (p.decision != PendingActionDecision.pending) return false;
    p.decision = PendingActionDecision.denied;
    notifyListeners();
    return true;
  }

  void clearPendingAction() {
    if (pendingAction == null) return;
    pendingAction = null;
    notifyListeners();
  }

  Map<String, dynamic> toStatusJson() {
    final p = playback;
    final pending = pendingAction?.toJsonIfActive();
    return {
      'ok': true,
      'bound': bound,
      'screen': {
        'resting': resting,
        'doNotDisturb': doNotDisturb,
        'brightness': brightness,
        'backlightAvailable': backlightAvailable,
        'blackout': blackout,
      },
      'presence': {
        'place': presencePlace,
        'updatedAt': presenceUpdatedAt,
        'mode': presenceMode,
      },
      'room': {
        'temperature': roomTemperature,
        'humidity': roomHumidity,
        'error': roomTempError,
        'batteryState': roomBatteryState,
        'batteryPercent': roomBatteryPercent,
        'batteryAlert': roomBatteryAlert,
      },
      'devices': devices.map((d) => d.toJson()).toList(),
      'services': {
        'hasDown': servicesHasDown,
        'summary': servicesSummary,
        'items': services,
      },
      'music': {
        'playing': p?.playing ?? false,
        'title': p?.title,
        'artist': p?.artist,
        'deviceName': p?.deviceName,
        'error': p?.error,
        'busy': musicBusy,
        'displayTitle': p?.displayTitle,
        'volume': p?.volume,
        'albumArtUrl': p?.albumArtUrl,
        'progressMs': p?.progressMs,
        'durationMs': p?.durationMs,
        'onNest': p?.onNest ?? false,
        'hasTrack': p?.hasTrack ?? false,
      },
      'health': health == null
          ? null
          : {
              'wifiOk': health!.wifiOk,
              'wifiLabel': health!.wifiLabel,
              'adminUrl': health!.adminUrl,
              'timeLabel': health!.timeLabel,
            },
      'pendingAction': pending,
    };
  }
}

class RuntimeDeviceSnapshot {
  const RuntimeDeviceSnapshot({
    required this.id,
    required this.name,
    required this.kind,
    required this.on,
    required this.online,
    this.brightness,
    this.error,
  });

  final String id;
  final String name;
  final String kind;
  final bool on;
  final bool online;
  final double? brightness;
  final String? error;

  factory RuntimeDeviceSnapshot.fromHome(DeviceConfig device, DeviceLightState state) {
    return RuntimeDeviceSnapshot(
      id: device.id,
      name: device.name,
      kind: device.kind,
      on: state.on,
      online: state.online,
      brightness: state.supportsBrightness ? state.brightness : null,
      error: state.error,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'kind': kind,
        'on': on,
        'online': online,
        if (brightness != null) 'brightness': brightness,
        if (error != null) 'error': error,
      };
}
