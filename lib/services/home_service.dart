import 'dart:async';
import 'dart:collection';

import 'package:http/http.dart' as http;

import '../models.dart';
import 'climate_history_store.dart';
import 'config_store.dart';
import 'tuya_local_service.dart';
import 'tuya_service.dart';

enum HomeScene { soir, dodo, fete }

class HomeService {
  HomeService(this.config) {
    _local = TuyaLocalService();
    for (final device in config.devices.where((d) => !d.isSensor)) {
      _lights[device.id] = const DeviceLightState();
    }
    unawaited(climateHistory.ensureLoaded());
  }

  AppConfig config;
  late TuyaLocalService _local;
  final ClimateHistoryStore climateHistory = ClimateHistoryStore();
  final Map<String, DeviceLightState> _lights = {};
  double? roomTemperature;
  double? roomHumidity;
  String? roomTempError;
  DateTime? roomTempUpdatedAt;
  String? roomBatteryState;
  int? roomBatteryPercent;
  String? roomBatteryAlert;
  HomeScene? activeScene;

  /// Empêche le sync 5s pendant une commande / scène.
  var busyLock = false;

  final Queue<Future<void> Function()> _queue = Queue();
  var _drainRunning = false;

  void updateConfig(AppConfig next) {
    config = next;
  }

  List<DeviceConfig> get devices => config.devices;

  List<DeviceConfig> get controllableDevices =>
      devices.where((d) => !d.isSensor).toList();

  List<DeviceConfig> get lights =>
      controllableDevices.where((d) => d.isLight).toList();

  DeviceConfig? get roomTempSensor {
    for (final d in devices) {
      if (d.isSensor && d.isTuya && !d.isDemo) return d;
    }
    // Fallback: tout Tuya non-lumière nommé temp/capteur
    for (final d in devices) {
      if (!d.isTuya || d.isDemo || d.isLight) continue;
      final n = d.name.toLowerCase();
      if (n.contains('temp') || n.contains('capteur') || n.contains('sjm')) {
        return d;
      }
    }
    return null;
  }

  String? get offlineBanner {
    final offline = <String>[];
    for (final d in controllableDevices) {
      final st = lightState(d.id);
      if (!st.online || (st.error != null && st.error!.isNotEmpty)) {
        offline.add(d.name);
      }
    }
    // Température : affichée dans le panneau climat (pas dans ce bandeau).
    if (offline.isEmpty) return null;
    if (offline.length == 1) return '${offline.first} est hors ligne';
    return 'Hors ligne : ${offline.join(', ')}';
  }

  bool isOn(String id) => _lights[id]?.on ?? false;

  DeviceLightState lightState(String id) =>
      _lights[id] ?? const DeviceLightState();

  Future<void> toggle(String id) => setOn(id, !isOn(id));

  Future<void> setOn(String id, bool value) {
    return _enqueue(() async {
      final device = _find(id);
      if (device == null || device.isSensor) return;

      final current = lightState(id);

      try {
        if (device.isTuya && !device.isDemo) {
          // Clé locale = 100 % LAN, jamais le cloud Tuya.
          if (!device.hasLocalTuya || !await _local.canControl(device)) {
            throw StateError(
              'Clé locale manquante — contrôle cloud Tuya désactivé',
            );
          }
          final resolvedIp = await _local.setSwitch(device, value);
          await _rememberLocalIp(device, resolvedIp);
        } else if (!device.isDemo) {
          final url = value ? device.onUrl : device.offUrl;
          if (url != null && url.isNotEmpty) {
            await http.get(Uri.parse(url)).timeout(const Duration(seconds: 5));
          }
        }
        _lights[id] =
            current.copyWith(on: value, online: true, clearError: true);
      } catch (e) {
        final friendly = _friendlyError(e);
        _lights[id] = current.copyWith(
          online: false,
          error: friendly,
        );
        if (_looksOffline(friendly)) {
          await _forgetLocalIp(device);
        }
        rethrow;
      }
    });
  }

  Future<void> applyLight(
    String id, {
    required double hue,
    required double saturation,
    required double brightness,
  }) {
    return _enqueue(() async {
      final device = _find(id);
      if (device == null) return;
      try {
        if (device.isTuya && !device.isDemo) {
          // Couleur cloud désactivée : allume en local (blanc).
          if (!device.hasLocalTuya || !await _local.canControl(device)) {
            throw StateError('Clé locale manquante — pas de cloud Tuya');
          }
          final resolvedIp = await _local.setSwitch(device, true);
          await _rememberLocalIp(device, resolvedIp);
          _lights[id] = DeviceLightState(
            on: true,
            hue: hue,
            saturation: saturation,
            brightness: brightness,
            supportsColor: true,
            supportsBrightness: true,
            online: true,
          );
          return;
        }
        _lights[id] = lightState(id).copyWith(
          on: true,
          hue: hue,
          saturation: saturation,
          brightness: brightness,
          supportsColor: true,
          supportsBrightness: true,
          online: true,
          clearError: true,
        );
      } catch (e) {
        _lights[id] = lightState(id).copyWith(
          online: false,
          error: _friendlyError(e),
        );
        rethrow;
      }
    });
  }

  Future<void> resetWhite(String id) {
    return _enqueue(() async {
      final device = _find(id);
      if (device == null) return;
      try {
        if (device.isTuya && !device.isDemo) {
          if (!device.hasLocalTuya || !await _local.canControl(device)) {
            throw StateError('Clé locale manquante — pas de cloud Tuya');
          }
          final resolvedIp = await _local.setSwitch(device, true);
          await _rememberLocalIp(device, resolvedIp);
          _lights[id] = const DeviceLightState(
            on: true,
            brightness: 1,
            hue: 40,
            saturation: 0.08,
            supportsColor: true,
            supportsBrightness: true,
            online: true,
          );
          return;
        }
        _lights[id] = const DeviceLightState(
          on: true,
          brightness: 1,
          hue: 40,
          saturation: 0.08,
          supportsColor: true,
          supportsBrightness: true,
          online: true,
        );
      } catch (e) {
        _lights[id] = lightState(id).copyWith(
          online: false,
          error: _friendlyError(e),
        );
        rethrow;
      }
    });
  }

  /// Active une scène, ou la désactive si déjà active (toggle).
  /// Retourne la scène active après l'action (null = aucune).
  Future<HomeScene?> toggleScene(HomeScene scene) async {
    HomeScene? result;
    await _enqueue(() async {
      busyLock = true;
      try {
        if (activeScene == scene) {
          await _deactivateScene(scene);
          activeScene = null;
          result = null;
          return;
        }
        await _activateScene(scene);
        activeScene = scene;
        result = scene;
      } finally {
        busyLock = false;
      }
    });
    return result;
  }

  Future<void> _deactivateScene(HomeScene scene) async {
    // Retour "normal" : allumer en local.
    for (final d in lights) {
      if (!lightState(d.id).online && d.isTuya && !d.isDemo) continue;
      if (d.isTuya && !d.isDemo) {
        if (!d.hasLocalTuya) continue;
        final ip = await _local.setSwitch(d, true);
        await _rememberLocalIp(d, ip);
        _lights[d.id] = const DeviceLightState(
          on: true,
          brightness: 1,
          hue: 40,
          saturation: 0.08,
          supportsColor: true,
          supportsBrightness: true,
          online: true,
        );
      } else if (!d.isDemo) {
        final url = d.onUrl;
        if (url != null && url.isNotEmpty) {
          await http.get(Uri.parse(url)).timeout(const Duration(seconds: 5));
        }
        _lights[d.id] = lightState(d.id).copyWith(
          on: true,
          brightness: 1,
          hue: 40,
          saturation: 0.08,
        );
      }
    }
  }

  Future<void> _activateScene(HomeScene scene) async {
    switch (scene) {
      case HomeScene.soir:
        for (final d in lights) {
          if (!lightState(d.id).online && d.isTuya && !d.isDemo) continue;
          if (d.isTuya && !d.isDemo) {
            if (!d.hasLocalTuya) continue;
            final ip = await _local.setSwitch(d, true);
            await _rememberLocalIp(d, ip);
            _lights[d.id] = const DeviceLightState(
              on: true,
              brightness: 0.35,
              hue: 32,
              saturation: 0.55,
              supportsColor: true,
              supportsBrightness: true,
              online: true,
            );
          } else if (!d.isDemo) {
            final url = d.onUrl;
            if (url != null && url.isNotEmpty) {
              await http
                  .get(Uri.parse(url))
                  .timeout(const Duration(seconds: 5));
            }
            _lights[d.id] = lightState(d.id).copyWith(on: true);
          }
        }
      case HomeScene.dodo:
        for (final d in controllableDevices) {
          if (!lightState(d.id).online) continue;
          if (d.isTuya && !d.isDemo) {
            if (!d.hasLocalTuya) continue;
            final ip = await _local.setSwitch(d, false);
            await _rememberLocalIp(d, ip);
            _lights[d.id] =
                lightState(d.id).copyWith(on: false, clearError: true);
          } else if (!d.isDemo) {
            final url = d.offUrl;
            if (url != null && url.isNotEmpty) {
              await http
                  .get(Uri.parse(url))
                  .timeout(const Duration(seconds: 5));
            }
            _lights[d.id] = lightState(d.id).copyWith(on: false);
          }
        }
      case HomeScene.fete:
        final hues = [0.0, 120.0, 220.0, 280.0];
        var i = 0;
        for (final d in lights) {
          if (!lightState(d.id).online && d.isTuya && !d.isDemo) continue;
          final hue = hues[i % hues.length];
          i++;
          if (d.isTuya && !d.isDemo) {
            if (!d.hasLocalTuya) continue;
            final ip = await _local.setSwitch(d, true);
            await _rememberLocalIp(d, ip);
            _lights[d.id] = DeviceLightState(
              on: true,
              brightness: 0.85,
              hue: hue,
              saturation: 0.95,
              supportsColor: true,
              supportsBrightness: true,
              online: true,
            );
          }
        }
    }
  }

  Future<void> refreshClimate() => _refreshClimate();

  Future<void> refreshStates() async {
    if (busyLock || _drainRunning) return;
    // Capteur salon : timer dédié (_syncClimate), pas ici.
    for (final device in controllableDevices) {
      if (!device.isTuya || device.isDemo) continue;
      try {
        if (!device.hasLocalTuya || !await _local.canControl(device)) {
          _lights[device.id] = lightState(device.id).copyWith(
            online: false,
            error: 'Clé locale manquante',
          );
          continue;
        }
        final local = await _local.fetchState(device);
        if (local.state.online) {
          await _rememberLocalIp(device, local.ip);
          _lights[device.id] = local.state;
        } else {
          final err = local.state.error ?? 'Hors ligne';
          _lights[device.id] = local.state;
          if (_looksOffline(err)) {
            await _forgetLocalIp(device);
          }
        }
      } catch (e) {
        final prev = lightState(device.id);
        final friendly = _friendlyError(e);
        final hardOffline = friendly == 'Hors ligne' || _looksOffline(friendly);
        _lights[device.id] = prev.copyWith(
          online: hardOffline ? false : prev.online,
          error: friendly,
        );
        if (hardOffline) {
          await _forgetLocalIp(device);
        }
      }
    }
  }

  bool _looksOffline(String err) {
    final lower = err.toLowerCase();
    return lower.contains('hors ligne') ||
        lower.contains('introuvable') ||
        lower.contains('unable to find') ||
        lower.contains('unable to connect') ||
        lower.contains('network error') ||
        lower.contains('timeout') ||
        lower.contains('timed out');
  }

  /// Au-delà, une mesure cloud n'est plus considérée comme fraîche.
  static const _climateFreshMax = Duration(hours: 2);

  Future<void> _refreshClimate() async {
    final sensor = roomTempSensor;
    if (sensor == null) {
      roomTempError = null;
      return;
    }

    double? bestTemp;
    double? bestHumidity;
    DateTime? bestAt;
    String? lastError;
    double? staleTemp;
    double? staleHumidity;
    DateTime? staleAt;
    String? bestBatteryState;
    int? bestBatteryPercent;

    // 1) LAN d'abord si clé locale — vraie lecture live (capteur Wi‑Fi).
    if (sensor.hasLocalTuya && await _local.canControl(sensor)) {
      try {
        final climate = await _local.fetchClimate(sensor);
        // Prefetch / cache IP dès qu'on a une adresse (même sans temp).
        await _rememberLocalIp(sensor, climate.ip);
        bestBatteryState = climate.batteryState;
        bestBatteryPercent = climate.batteryPercent;
        if (climate.temp != null) {
          bestTemp = climate.temp;
          bestHumidity = climate.humidity;
          bestAt = DateTime.now();
          lastError = null;
        } else if (climate.error != null) {
          lastError = _friendlyError(climate.error!);
          if (_looksOffline(climate.error!)) {
            await _forgetLocalIp(sensor);
          }
        }
      } catch (e) {
        lastError = _friendlyError(e);
        if (_looksOffline(lastError)) {
          await _forgetLocalIp(sensor);
        }
      }
    } else if (sensor.isTuya && !sensor.hasLocalTuya) {
      lastError = 'Clé locale manquante (réglages → clés LAN)';
    }

    // 2) Cloud — seulement si LAN n'a rien donné de frais.
    if (bestTemp == null &&
        sensor.isTuya &&
        (sensor.tuyaDeviceId ?? '').trim().isNotEmpty &&
        config.tuya.isConfigured) {
      try {
        final cloud = await TuyaService(config.tuya).fetchClimate(
          sensor.tuyaDeviceId!.trim(),
        );
        bestBatteryState ??= cloud.batteryState;
        bestBatteryPercent ??= cloud.batteryPercent;
        if (cloud.temp != null) {
          final at = cloud.reportedAt;
          final age = at == null ? null : DateTime.now().difference(at);
          final fresh = at == null || age == null || age <= _climateFreshMax;
          if (fresh) {
            bestTemp = cloud.temp;
            bestHumidity = cloud.humidity;
            bestAt = at ?? DateTime.now();
            lastError = null;
          } else {
            staleTemp = cloud.temp;
            staleHumidity = cloud.humidity;
            staleAt = at;
            final hours = age.inHours;
            lastError =
                'Capteur endormi (cloud: il y a ${hours}h) — piles / Wi‑Fi';
          }
        } else {
          lastError ??= 'Capteur hors ligne (Wi‑Fi / Smart Life)';
        }
      } catch (e) {
        lastError ??= _friendlyError(e);
      }
    }

    roomBatteryState = bestBatteryState;
    roomBatteryPercent = bestBatteryPercent;
    roomBatteryAlert = _batteryWarning(bestBatteryState, bestBatteryPercent);

    if (bestTemp != null) {
      roomTemperature = bestTemp;
      if (bestHumidity != null) roomHumidity = bestHumidity;
      roomTempUpdatedAt = bestAt ?? DateTime.now();
      roomTempError = null;
      unawaited(
        climateHistory.record(bestTemp, humidity: bestHumidity),
      );
      return;
    }

    // 3) Shadow cloud périmé : on affiche la valeur mais sans polluer l'historique.
    if (staleTemp != null) {
      roomTemperature = staleTemp;
      if (staleHumidity != null) roomHumidity = staleHumidity;
      roomTempUpdatedAt = staleAt;
      roomTempError = lastError ?? 'Dernière mesure cloud périmée';
      return;
    }

    // 4) Historique local en secours.
    await climateHistory.ensureLoaded();
    final samples = climateHistory.samples;
    if (samples.isNotEmpty) {
      final last = samples.last;
      roomTemperature = last.temp;
      roomHumidity = last.humidity ?? roomHumidity;
      roomTempUpdatedAt = last.at;
      roomTempError = lastError ?? 'Dernière mesure en cache';
      return;
    }

    roomTempError = lastError ?? 'Capteur indisponible';
  }

  String? _batteryWarning(String? state, int? percent) {
    final s = (state ?? '').toLowerCase();
    if (s == 'low' || s.contains('low') || s == 'replace') {
      return 'Piles faibles — change-les bientôt';
    }
    if (percent != null && percent <= 20) {
      return 'Piles à $percent% — change-les bientôt';
    }
    return null;
  }

  Future<void> _forgetLocalIp(DeviceConfig device) async {
    if ((device.tuyaLocalIp ?? '').trim().isEmpty) return;
    final nextDevices = config.devices.map((d) {
      if (d.id != device.id) return d;
      return d.copyWith(tuyaLocalIp: '');
    }).toList();
    config = config.copyWith(devices: nextDevices);
    try {
      await ConfigStore.save(config);
    } catch (_) {}
  }

  Future<void> allOff() async {
    for (final device in controllableDevices) {
      if (device.isLight || device.kind == 'switch') {
        await setOn(device.id, false);
      }
    }
  }

  /// Mode « je pars » : tout éteindre (scène active annulée).
  Future<void> leaveHome() async {
    await allOff();
    activeScene = null;
  }

  /// Mode « je rentre » : annule la scène active (lumières inchangées).
  Future<void> arriveHome() async {
    activeScene = null;
  }

  Future<void> _enqueue(Future<void> Function() job) {
    final completer = Completer<void>();
    _queue.add(() async {
      try {
        busyLock = true;
        await job();
        completer.complete();
      } catch (e, st) {
        completer.completeError(e, st);
      } finally {
        busyLock = false;
      }
    });
    unawaited(_drain());
    return completer.future;
  }

  Future<void> _drain() async {
    if (_drainRunning) return;
    _drainRunning = true;
    while (_queue.isNotEmpty) {
      final job = _queue.removeFirst();
      await job();
    }
    _drainRunning = false;
  }

  String _friendlyError(Object e) {
    var s = '$e';
    while (s.startsWith('Bad state: ')) {
      s = s.substring('Bad state: '.length);
    }
    final lower = s.toLowerCase();
    if (lower.contains('unable to find device') ||
        lower.contains('not found on lan') ||
        lower.contains('network')) {
      return 'Introuvable sur le Wi‑Fi (IP / hors ligne)';
    }
    if (lower.contains('timeout') || lower.contains('socket')) {
      return 'Réseau / timeout';
    }
    if (lower.contains('offline') || lower.contains('hors ligne')) {
      return 'Hors ligne';
    }
    if (lower.contains('clé locale')) {
      return s;
    }
    return s.length > 80 ? '${s.substring(0, 77)}…' : s;
  }

  /// Mémorise une IP LAN découverte (DHCP) et la sauvegarde.
  Future<void> _rememberLocalIp(DeviceConfig device, String? ip) async {
    final nextIp = (ip ?? '').trim();
    if (nextIp.isEmpty || nextIp == '0.0.0.0') return;
    if ((device.tuyaLocalIp ?? '').trim() == nextIp) return;
    final nextDevices = config.devices.map((d) {
      if (d.id != device.id) return d;
      return d.copyWith(tuyaLocalIp: nextIp);
    }).toList();
    config = config.copyWith(devices: nextDevices);
    try {
      await ConfigStore.save(config);
    } catch (_) {
      // Mémoire OK même si le disque refuse.
    }
  }

  DeviceConfig? _find(String id) {
    for (final d in devices) {
      if (d.id == id) return d;
    }
    return null;
  }
}
