import 'dart:convert';
import 'dart:io';

import '../models.dart';

/// Contrôle Tuya en local (LAN) via tinytuya — sans quota cloud.
class TuyaLocalService {
  TuyaLocalService();

  static const scriptCandidates = [
    '/opt/salon/tuya_local.py',
    'pi/tuya_local.py',
  ];

  String? _scriptPath;

  Future<String?> _resolveScript() async {
    if (_scriptPath != null) return _scriptPath;
    for (final p in scriptCandidates) {
      if (await File(p).exists()) {
        _scriptPath = p;
        return p;
      }
    }
    final local = File('pi/tuya_local.py');
    if (await local.exists()) {
      _scriptPath = local.path;
      return _scriptPath;
    }
    return null;
  }

  Future<bool> canControl(DeviceConfig device) async {
    final key = device.tuyaLocalKey?.trim() ?? '';
    final id = device.tuyaDeviceId?.trim() ?? '';
    if (key.isEmpty || id.isEmpty) return false;
    return await _resolveScript() != null;
  }

  /// Allume/éteint. Renvoie l'IP réellement utilisée (peut changer après rescan).
  Future<String?> setSwitch(DeviceConfig device, bool on) async {
    final script = await _resolveScript();
    if (script == null) {
      throw StateError('tuya_local.py introuvable — push l’app sur le Pi');
    }
    final id = device.tuyaDeviceId!.trim();
    final key = device.tuyaLocalKey!.trim();
    final ip = (device.tuyaLocalIp ?? '').trim();
    final result = await _run([
      script,
      'switch',
      id,
      key,
      if (ip.isNotEmpty) ip,
      on ? 'on' : 'off',
    ]);
    if (result['ok'] != true) {
      throw StateError(result['error']?.toString() ?? 'Local Tuya échoué');
    }
    final resolved = (result['ip'] ?? '').toString().trim();
    return resolved.isEmpty ? null : resolved;
  }

  Future<({DeviceLightState state, String? ip})> fetchState(
    DeviceConfig device,
  ) async {
    final script = await _resolveScript();
    if (script == null) {
      return (
        state: const DeviceLightState(online: false, error: 'script manquant'),
        ip: null,
      );
    }
    final id = device.tuyaDeviceId?.trim() ?? '';
    final key = device.tuyaLocalKey?.trim() ?? '';
    if (id.isEmpty || key.isEmpty) {
      return (
        state: const DeviceLightState(online: false, error: 'clé locale manquante'),
        ip: null,
      );
    }
    final ip = (device.tuyaLocalIp ?? '').trim();
    try {
      final result = await _run([
        script,
        'status',
        id,
        key,
        if (ip.isNotEmpty) ip,
      ]);
      final resolved = (result['ip'] ?? '').toString().trim();
      final resolvedOrNull = resolved.isEmpty ? null : resolved;
      if (result['ok'] != true) {
        return (
          state: DeviceLightState(
            online: false,
            error: result['error']?.toString() ?? 'Local offline',
          ),
          ip: resolvedOrNull,
        );
      }
      return (
        state: DeviceLightState(
          on: result['on'] == true,
          online: true,
          supportsBrightness: true,
          supportsColor: true,
        ),
        ip: resolvedOrNull,
      );
    } catch (e) {
      return (state: DeviceLightState(online: false, error: '$e'), ip: null);
    }
  }

  /// Lit température / humidité / piles en LAN (capteur Tuya).
  Future<
      ({
        double? temp,
        double? humidity,
        String? batteryState,
        int? batteryPercent,
        String? ip,
        String? error,
      })> fetchClimate(DeviceConfig device) async {
    final script = await _resolveScript();
    if (script == null) {
      return (
        temp: null,
        humidity: null,
        batteryState: null,
        batteryPercent: null,
        ip: null,
        error: 'script manquant',
      );
    }
    final id = device.tuyaDeviceId?.trim() ?? '';
    final key = device.tuyaLocalKey?.trim() ?? '';
    if (id.isEmpty || key.isEmpty) {
      return (
        temp: null,
        humidity: null,
        batteryState: null,
        batteryPercent: null,
        ip: null,
        error: 'clé locale manquante',
      );
    }
    final ip = (device.tuyaLocalIp ?? '').trim();
    try {
      final result = await _run([
        script,
        'status',
        id,
        key,
        if (ip.isNotEmpty) ip,
      ]);
      final resolved = (result['ip'] ?? '').toString().trim();
      final resolvedOrNull = resolved.isEmpty ? null : resolved;
      if (result['ok'] != true) {
        return (
          temp: null,
          humidity: null,
          batteryState: null,
          batteryPercent: null,
          ip: resolvedOrNull,
          error: result['error']?.toString() ?? 'Capteur hors ligne',
        );
      }
      double? temp;
      double? humidity;
      final t = result['temperature'];
      final h = result['humidity'];
      if (t is num) temp = t.toDouble();
      if (h is num) humidity = h.toDouble();
      String? batteryState = result['battery_state']?.toString();
      int? batteryPercent;
      final bp = result['battery_percent'] ?? result['battery_percentage'];
      if (bp is num) batteryPercent = bp.round();
      // Fallback : parse DPS côté Dart si le script n’a rien trouvé
      if (temp == null || humidity == null || batteryState == null) {
        final dps = result['dps'];
        if (dps is Map) {
          final parsed = _parseClimateDps(
            dps.map((k, v) => MapEntry(k.toString(), v)),
          );
          temp ??= parsed.temp;
          humidity ??= parsed.humidity;
          batteryState ??= parsed.batteryState;
          batteryPercent ??= parsed.batteryPercent;
        }
      }
      if (temp == null && humidity == null) {
        return (
          temp: null,
          humidity: null,
          batteryState: batteryState,
          batteryPercent: batteryPercent,
          ip: resolvedOrNull,
          error: 'Pas de température dans les DPS',
        );
      }
      return (
        temp: temp,
        humidity: humidity,
        batteryState: batteryState,
        batteryPercent: batteryPercent,
        ip: resolvedOrNull,
        error: null,
      );
    } catch (e) {
      final msg = '$e';
      final lower = msg.toLowerCase();
      final friendly = lower.contains('unable to find') ||
              lower.contains('not found on lan')
          ? 'Introuvable sur le Wi‑Fi'
          : msg;
      return (
        temp: null,
        humidity: null,
        batteryState: null,
        batteryPercent: null,
        ip: null,
        error: friendly,
      );
    }
  }

  ({
    double? temp,
    double? humidity,
    String? batteryState,
    int? batteryPercent,
  }) _parseClimateDps(Map<String, dynamic> dps) {
    double? asNum(dynamic v) {
      if (v is bool) return null;
      if (v is num) return v.toDouble();
      return double.tryParse('$v');
    }

    double? normTemp(double? n) {
      if (n == null) return null;
      var x = n;
      if (x.abs() > 800) {
        x /= 100;
      } else if (x.abs() > 80) {
        x /= 10;
      }
      if (x < -40 || x > 80) return null;
      return x;
    }

    double? normHum(double? n) {
      if (n == null) return null;
      var x = n;
      if (x > 1000) {
        x /= 100;
      } else if (x > 100) {
        x /= 10;
      }
      if (x < 0 || x > 100) return null;
      return x;
    }

    double? temp;
    double? humidity;
    const tempKeys = [
      'temp_current',
      'va_temperature',
      'temperature',
      'temp_value',
      '1',
      '8',
      '10',
      '101',
      '102',
      '103',
    ];
    const humKeys = [
      'humidity_value',
      'va_humidity',
      'humidity',
      '2',
      '9',
      '104',
    ];
    for (final k in tempKeys) {
      if (!dps.containsKey(k)) continue;
      temp = normTemp(asNum(dps[k]));
      if (temp != null) break;
    }
    for (final k in humKeys) {
      if (!dps.containsKey(k)) continue;
      humidity = normHum(asNum(dps[k]));
      if (humidity != null) break;
    }
    if (temp == null) {
      for (final e in dps.entries) {
        final k = e.key.toLowerCase();
        if (!k.contains('temp')) continue;
        temp = normTemp(asNum(e.value));
        if (temp != null) break;
      }
    }
    if (humidity == null) {
      for (final e in dps.entries) {
        final k = e.key.toLowerCase();
        if (!k.contains('humid') && !k.contains('rh')) continue;
        humidity = normHum(asNum(e.value));
        if (humidity != null) break;
      }
    }
    String? batteryState;
    int? batteryPercent;
    for (final k in const [
      'battery_state',
      'battery_status',
      'va_battery',
      'battery',
    ]) {
      if (!dps.containsKey(k)) continue;
      final v = dps[k];
      if (v is String && v.trim().isNotEmpty) {
        batteryState = v.trim().toLowerCase();
        break;
      }
      final n = asNum(v);
      if (n != null && n >= 0 && n <= 100) {
        batteryPercent = n.round();
        break;
      }
    }
    for (final k in const [
      'battery_percentage',
      'battery_percent',
      'residual_electricity',
      '3',
      '4',
    ]) {
      if (!dps.containsKey(k)) continue;
      var n = asNum(dps[k]);
      if (n == null) continue;
      if (n > 100) n = n <= 1000 ? n / 10 : n / 100;
      if (n >= 0 && n <= 100) {
        batteryPercent = n.round();
        break;
      }
    }
    if (batteryState == null && batteryPercent != null) {
      batteryState = batteryPercent <= 20
          ? 'low'
          : (batteryPercent <= 50 ? 'middle' : 'high');
    }
    return (
      temp: temp,
      humidity: humidity,
      batteryState: batteryState,
      batteryPercent: batteryPercent,
    );
  }

  Future<Map<String, dynamic>> cloudKeys({
    required String accessId,
    required String accessSecret,
    String region = 'eu',
  }) async {
    final script = await _resolveScript();
    if (script == null) {
      return {'ok': false, 'error': 'tuya_local.py introuvable'};
    }
    return _run([
      script,
      'cloud-keys',
      accessId,
      accessSecret,
      region,
    ]);
  }

  Future<Map<String, dynamic>> _run(List<String> args) async {
    final procs = <String>['python3', 'python'];
    Object? last;
    for (final bin in procs) {
      try {
        final proc = await Process.run(
          bin,
          args,
          environment: {'PYTHONUNBUFFERED': '1'},
        ).timeout(const Duration(seconds: 45));
        final raw = '${proc.stdout}'.trim();
        if (raw.isEmpty) {
          last = proc.stderr.toString().trim().isEmpty
              ? 'sortie vide (code ${proc.exitCode})'
              : proc.stderr.toString().trim();
          continue;
        }
        final line = raw.split('\n').lastWhere(
              (l) => l.trim().startsWith('{'),
              orElse: () => raw,
            );
        return jsonDecode(line) as Map<String, dynamic>;
      } catch (e) {
        last = e;
      }
    }
    return {'ok': false, 'error': '$last'};
  }
}
