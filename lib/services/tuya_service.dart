import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import '../models.dart';

/// Client Tuya Cloud (Smart Life).
class TuyaService {
  TuyaService(this.config);

  final TuyaConfig config;

  String? _token;
  DateTime? _tokenExpiry;
  final Map<String, String> _switchCodeByDevice = {};
  final Map<String, Map<String, dynamic>> _codesByDevice = {};

  static const euEndpoints = <String>[
    'https://openapi-weaz.tuyaeu.com',
    'https://openapi.tuyaeu.com',
  ];

  static const _switchPreference = <String>[
    'switch_led',
    'switch_led_1',
    'switch_1',
    'switch',
    'Power',
    'switch_led_2',
  ];

  String get _clientId => config.accessId.trim();
  String get _secret => config.accessSecret.trim();

  String get _base {
    final e = config.endpoint.trim();
    if (e.endsWith('/')) return e.substring(0, e.length - 1);
    return e.isEmpty ? euEndpoints.first : e;
  }

  /// Diagnostic pour l'UI admin.
  Future<Map<String, dynamic>> diagnose(String deviceId) async {
    final out = <String, dynamic>{
      'endpointConfigured': _base,
      'accessIdLen': _clientId.length,
      'accessSecretLen': _secret.length,
      'deviceId': deviceId.trim(),
      'piTimeUtc': DateTime.now().toUtc().toIso8601String(),
      'piTimeLocal': DateTime.now().toIso8601String(),
    };

    if (_clientId.isEmpty || _secret.isEmpty) {
      out['ok'] = false;
      out['error'] = 'Access ID / Secret manquants';
      return out;
    }

    final tried = <String>[];
    Object? lastError;
    final endpoints = <String>{
      _base,
      ...euEndpoints,
    }.toList();

    for (final endpoint in endpoints) {
      tried.add(endpoint);
      try {
        _token = null;
        _tokenExpiry = null;
        final token = await _accessToken(base: endpoint, force: true);
        out['endpointWorking'] = endpoint;
        out['token'] = 'ok (${token.substring(0, 8)}...)';

        final id = deviceId.trim();
        if (id.isEmpty) {
          out['ok'] = true;
          out['tried'] = tried;
          out['hint'] =
              'Token OK sur $endpoint. Mets cet endpoint dans les reglages.';
          return out;
        }

        try {
          final status = await _deviceStatus(id, base: endpoint);
          out['statusRaw'] = status;
          out['statusSource'] = status['_source'];
          final codes = _statusToMap(status);
          out['statusCodes'] = codes;
          out['statusCodeKeys'] = codes.keys.toList();

          final temp = _parseTemperature(codes);
          final humidity = _parseHumidity(codes);
          if (temp != null || humidity != null) {
            out['climate'] = {
              'temp': temp,
              'humidity': humidity,
            };
            out['ok'] = true;
            out['tried'] = tried;
            out['hint'] =
                'Capteur OK (temp/humidite). Endpoint: $endpoint';
            return out;
          }

          if (codes.isEmpty) {
            out['ok'] = false;
            out['tried'] = tried;
            out['error'] = 'Status vide (capteur batterie / wake)';
            out['hint'] =
                'Le 001TH0202 renvoie souvent un status vide tant qu il '
                'n a pas emis. Secoue/approche le capteur, attends 1 min, '
                'retente. Verifie aussi Cloud > Device Debug.';
            return out;
          }

          final code = await _resolveSwitchCode(id, base: endpoint);
          out['switchCode'] = code;
          await _sendCommands(id, [
            {'code': code, 'value': true},
          ], base: endpoint);
          await Future<void>.delayed(const Duration(milliseconds: 700));
          await _sendCommands(id, [
            {'code': code, 'value': false},
          ], base: endpoint);
          out['toggle'] = 'ok (on puis off)';
          out['ok'] = true;
          out['tried'] = tried;
          out['hint'] =
              'OK. Mets cet endpoint dans le champ Endpoint: $endpoint';
          return out;
        } catch (deviceError) {
          out['ok'] = false;
          out['tried'] = tried;
          out['error'] = '$deviceError';
          final err = '$deviceError';
          if (err.contains('28841004') ||
              err.toLowerCase().contains('trial edition') ||
              err.toLowerCase().contains('quota')) {
            out['hint'] = _hintForError(err);
          } else {
            out['hint'] =
                'Token OK sur $endpoint, mais le device echoue. '
                'Mets Endpoint=$endpoint puis: Cloud > Devices > Link Tuya App Account '
                '(QR Smart Life) et active IoT Core. Device doit etre Online.';
          }
          return out;
        }
      } catch (e) {
        lastError = e;
      }
    }

    out['ok'] = false;
    out['tried'] = tried;
    out['error'] = '$lastError';
    out['hint'] = _hintForError('$lastError');
    return out;
  }

  String _hintForError(String err) {
    final lower = err.toLowerCase();
    if (lower.contains('28841004') ||
        lower.contains('trial edition') ||
        lower.contains('quota')) {
      return 'Projet Tuya en Trial : quota API epuise (28841004). '
          'Sur iot.tuya.com → ton projet → passe en Standard / souscription IoT Core '
          '(ou demande une extension Trial). Relance ensuite le diagnostic.';
    }
    if (lower.contains('sign invalid') || lower.contains('1004')) {
      return 'Horloge Pi fausse (ntp) OU Access Secret incorrect OU mauvais data center. '
          'Sur le Pi: sudo timedatectl set-ntp true && date -u';
    }
    if (lower.contains('permission') || lower.contains('not exist')) {
      return 'Compte Smart Life pas lie au projet, ou device pas dans Devices.';
    }
    return 'Verifie Access ID/Secret, data center, et que la lampe est Online dans iot.tuya.com';
  }

  Future<void> setSwitch(
    String deviceId,
    bool on, {
    String? preferredCode,
  }) async {
    final id = deviceId.trim();
    if (id.isEmpty) throw StateError('tuyaDeviceId vide');
    _ensureConfigured();
    // Évite un status cloud (coûteux / quota) : code connu ou switch_led.
    final preferred = (preferredCode ?? '').trim();
    final cached = _switchCodeByDevice[id];
    final code = preferred.isNotEmpty
        ? preferred
        : (cached ?? 'switch_led');
    try {
      await _sendCommands(id, [
        {'code': code, 'value': on},
      ]);
      _switchCodeByDevice[id] = code;
      return;
    } catch (e) {
      final msg = '$e';
      if (msg.contains('28841004') ||
          msg.toLowerCase().contains('trial edition') ||
          msg.toLowerCase().contains('quota')) {
        rethrow;
      }
      // Fallback : résoudre le vrai code DP.
      final resolved = await _resolveSwitchCode(id);
      if (resolved == code) rethrow;
      await _sendCommands(id, [
        {'code': resolved, 'value': on},
      ]);
    }
  }

  Future<DeviceLightState> fetchLightState(String deviceId) async {
    final id = deviceId.trim();
    _ensureConfigured();
    final online = await isDeviceOnline(id);
    if (!online) {
      return const DeviceLightState(
        online: false,
        error: 'Hors ligne',
      );
    }
    final status = await _deviceStatus(id);
    final codes = _statusToMap(status);
    _codesByDevice[id] = codes;
    return _parseLightState(codes).copyWith(online: true, clearError: true);
  }

  /// true si le device repond Online dans le cloud Tuya.
  Future<bool> isDeviceOnline(String deviceId) async {
    final id = deviceId.trim();
    _ensureConfigured();
    final map = await _deviceInfo(id);
    final result = map['result'];
    if (result is Map) {
      final online = result['online'];
      if (online is bool) return online;
      if (online is num) return online != 0;
      if (online is String) {
        return online.toLowerCase() == 'true' || online == '1';
      }
    }
    return true;
  }

  /// Applique couleur HSV + intensite (0..1). Allume la lampe.
  Future<DeviceLightState> applyLight({
    required String deviceId,
    required double hue,
    required double saturation,
    required double brightness,
  }) async {
    final id = deviceId.trim();
    _ensureConfigured();
    final codes = _codesByDevice[id] ??
        _statusToMap(await _deviceStatus(id));
    _codesByDevice[id] = codes;

    final switchCode = await _resolveSwitchCode(id);
    final h = hue.round().clamp(0, 360);
    final s01 = saturation.clamp(0.0, 1.0);
    final b01 = brightness.clamp(0.05, 1.0);

    final commands = <Map<String, dynamic>>[
      {'code': switchCode, 'value': true},
    ];

    final hasColourV2 = codes.containsKey('colour_data_v2');
    final hasColour = codes.containsKey('colour_data');
    final hasBrightV2 = codes.containsKey('bright_value_v2');
    final hasBright = codes.containsKey('bright_value');
    final hasWorkMode = codes.containsKey('work_mode');

    if (hasColourV2 || hasColour) {
      if (hasWorkMode) {
        commands.add({'code': 'work_mode', 'value': 'colour'});
      }
      if (hasColourV2) {
        commands.add({
          'code': 'colour_data_v2',
          'value': {
            'h': h,
            's': (s01 * 1000).round().clamp(0, 1000),
            'v': (b01 * 1000).round().clamp(10, 1000),
          },
        });
      } else {
        // colour_data: souvent JSON h/s/v (0-255 ou 0-1000) — on envoie 0-255.
        commands.add({
          'code': 'colour_data',
          'value': {
            'h': h,
            's': (s01 * 255).round().clamp(0, 255),
            'v': (b01 * 255).round().clamp(25, 255),
          },
        });
      }
    } else if (hasBrightV2 || hasBright) {
      if (hasWorkMode) {
        commands.add({'code': 'work_mode', 'value': 'white'});
      }
      if (hasBrightV2) {
        commands.add({
          'code': 'bright_value_v2',
          'value': (10 + b01 * 990).round().clamp(10, 1000),
        });
      } else {
        commands.add({
          'code': 'bright_value',
          'value': (25 + b01 * 230).round().clamp(25, 255),
        });
      }
    }

    await _sendCommands(id, commands);

    return DeviceLightState(
      on: true,
      brightness: b01,
      hue: h.toDouble(),
      saturation: s01,
      supportsColor: hasColourV2 || hasColour,
      supportsBrightness: hasBrightV2 || hasBright || hasColourV2 || hasColour,
    );
  }

  /// Blanc + intensite max (mode normal).
  Future<DeviceLightState> resetWhite(String deviceId) async {
    final id = deviceId.trim();
    _ensureConfigured();
    final codes = _codesByDevice[id] ??
        _statusToMap(await _deviceStatus(id));
    _codesByDevice[id] = codes;

    final switchCode = await _resolveSwitchCode(id);
    final commands = <Map<String, dynamic>>[
      {'code': switchCode, 'value': true},
    ];
    if (codes.containsKey('work_mode')) {
      commands.add({'code': 'work_mode', 'value': 'white'});
    }
    if (codes.containsKey('bright_value_v2')) {
      commands.add({'code': 'bright_value_v2', 'value': 1000});
    } else if (codes.containsKey('bright_value')) {
      commands.add({'code': 'bright_value', 'value': 255});
    }
    if (codes.containsKey('temp_value_v2')) {
      commands.add({'code': 'temp_value_v2', 'value': 500});
    } else if (codes.containsKey('temp_value')) {
      commands.add({'code': 'temp_value', 'value': 128});
    }
    await _sendCommands(id, commands);
    return const DeviceLightState(
      on: true,
      brightness: 1,
      hue: 40,
      saturation: 0.08,
      supportsColor: true,
      supportsBrightness: true,
    );
  }

  /// Temperature (°C) depuis un capteur Tuya (ex. SJM).
  Future<double?> fetchTemperature(String deviceId) async {
    final id = deviceId.trim();
    _ensureConfigured();
    final status = await _deviceStatus(id);
    final codes = _statusToMap(status);
    return _parseTemperature(codes);
  }

  /// Humidite (%) si le capteur l'expose.
  Future<double?> fetchHumidity(String deviceId) async {
    final id = deviceId.trim();
    _ensureConfigured();
    final status = await _deviceStatus(id);
    final codes = _statusToMap(status);
    return _parseHumidity(codes);
  }

  Future<
      ({
        double? temp,
        double? humidity,
        DateTime? reportedAt,
        String? batteryState,
        int? batteryPercent,
      })> fetchClimate(String deviceId) async {
    final id = deviceId.trim();
    _ensureConfigured();
    final endpoints = <String>{_base, ...euEndpoints}.toList();
    Object? lastError;
    ({
      double? temp,
      double? humidity,
      DateTime? reportedAt,
      String? batteryState,
      int? batteryPercent,
    })? best;

    for (final endpoint in endpoints) {
      try {
        if (endpoint != _base) {
          _token = null;
          _tokenExpiry = null;
        }
        // Shadow et live séparés (sans fallback croisé) : on garde le plus frais.
        for (final preferShadow in const [true, false]) {
          try {
            final status = await _deviceStatus(
              id,
              base: endpoint,
              preferShadow: preferShadow,
              allowFallback: false,
            );
            final codes = _statusToMap(status);
            final temp = _parseTemperature(codes);
            final humidity = _parseHumidity(codes);
            if (temp == null && humidity == null) continue;
            final at = _parseReportedAt(status);
            final batt = _parseBattery(codes);
            final candidate = (
              temp: temp,
              humidity: humidity,
              reportedAt: at,
              batteryState: batt.state,
              batteryPercent: batt.percent,
            );
            if (best == null) {
              best = candidate;
              continue;
            }
            final bestAt = best.reportedAt;
            if (at != null && (bestAt == null || at.isAfter(bestAt))) {
              best = candidate;
            }
          } catch (e) {
            lastError = e;
          }
        }
        if (best?.temp != null) return best!;
      } catch (e) {
        lastError = e;
      }
    }
    if (best != null) return best;
    if (lastError != null) throw StateError('$lastError');
    return (
      temp: null,
      humidity: null,
      reportedAt: null,
      batteryState: null,
      batteryPercent: null,
    );
  }

  ({String? state, int? percent}) _parseBattery(Map<String, dynamic> codes) {
    String? state;
    int? percent;
    for (final key in const [
      'battery_state',
      'battery_status',
      'va_battery',
      'battery',
    ]) {
      if (!codes.containsKey(key)) continue;
      final v = codes[key];
      if (v is String && v.trim().isNotEmpty) {
        state = v.trim().toLowerCase();
        break;
      }
      final n = _asNum(v);
      if (n != null && n >= 0 && n <= 100) {
        percent = n.round();
        break;
      }
    }
    for (final key in const [
      'battery_percentage',
      'battery_percent',
      'residual_electricity',
    ]) {
      if (!codes.containsKey(key)) continue;
      var n = _asNum(codes[key]);
      if (n == null) continue;
      if (n > 100) n = n <= 1000 ? n / 10 : n / 100;
      if (n >= 0 && n <= 100) {
        percent = n.round();
        break;
      }
    }
    if (state == null && percent != null) {
      state = percent <= 20 ? 'low' : (percent <= 50 ? 'middle' : 'high');
    }
    return (state: state, percent: percent);
  }

  Map<String, int> _propertyTimes(Map<String, dynamic> status) {
    final out = <String, int>{};
    final result = status['result'];
    if (result is! Map) return out;
    final props = result['properties'];
    if (props is! List) return out;
    for (final item in props) {
      if (item is! Map) continue;
      final code = '${item['code'] ?? ''}';
      final t = item['time'];
      if (code.isEmpty || t is! num) continue;
      out[code] = t.toInt();
    }
    return out;
  }

  DateTime? _parseReportedAt(Map<String, dynamic> status) {
    // time peut être sur raw shadow ou sur enveloppe normalisée.
    final result = status['result'];
    final items = <dynamic>[];
    if (result is Map && result['properties'] is List) {
      items.addAll(result['properties'] as List);
    } else if (result is List) {
      items.addAll(result);
    }
    const climateCodes = {
      'temp_current',
      'va_temperature',
      'temperature',
      'temp_value',
      'temp_current_external',
      'temp_indoor',
      'humidity_value',
      'va_humidity',
      'humidity',
    };
    int? best;
    for (final item in items) {
      if (item is! Map) continue;
      final code = '${item['code'] ?? ''}';
      final lower = code.toLowerCase();
      final isClimate = climateCodes.contains(code) ||
          climateCodes.contains(lower) ||
          ((lower.contains('temp') || lower.contains('humid')) &&
              !lower.contains('set') &&
              !lower.contains('unit') &&
              !lower.contains('calibr') &&
              !lower.contains('alarm') &&
              !lower.contains('period') &&
              !lower.contains('sensit'));
      if (!isClimate) continue;
      final t = item['time'];
      if (t is! num) continue;
      var ms = t.toInt();
      // Secondes Unix (10 chiffres) → ms
      if (ms > 1000000000 && ms < 1000000000000) {
        ms *= 1000;
      }
      if (ms < 1000000000000) continue;
      if (best == null || ms > best) best = ms;
    }
    if (best == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(best);
  }

  double? _parseTemperature(Map<String, dynamic> codes) {
    const keys = [
      'temp_current',
      'va_temperature',
      'temperature',
      'temp_value',
      'temp_current_external',
      'temp_current_f',
      'temp_indoor',
      'TempCurrent',
      'Temp',
      'temp',
      '1', // DP id brut (certains shadow)
    ];
    for (final key in keys) {
      if (!codes.containsKey(key)) continue;
      final parsed = _normalizeTemp(_asNum(codes[key]));
      if (parsed != null) return parsed;
    }
    for (final e in codes.entries) {
      final k = e.key.toLowerCase();
      if (!k.contains('temp') ||
          k.contains('set') ||
          k.contains('calibration') ||
          k.contains('unit') ||
          k.contains('alarm') ||
          k.contains('periodic') ||
          k.contains('sensitivity')) {
        continue;
      }
      final parsed = _normalizeTemp(_asNum(e.value));
      if (parsed != null) return parsed;
    }
    return null;
  }

  double? _normalizeTemp(double? n) {
    if (n == null) return null;
    // ×10 classique (215 → 21.5). ×100 rare.
    if (n.abs() > 800) return n / 100.0;
    if (n.abs() > 80) return n / 10.0;
    if (n < -40 || n > 80) return null;
    return n;
  }

  double? _parseHumidity(Map<String, dynamic> codes) {
    const keys = [
      'humidity_value',
      'va_humidity',
      'humidity',
      'humid',
      'rh_value',
      'Humidity',
      '2',
    ];
    for (final key in keys) {
      if (!codes.containsKey(key)) continue;
      final n = _asNum(codes[key]);
      if (n == null) continue;
      // scale 1 : 615 → 61.5 % ; parfois déjà en % (61)
      if (n > 1000) return (n / 100.0).clamp(0, 100);
      if (n > 100) return (n / 10.0).clamp(0, 100);
      return n.clamp(0, 100);
    }
    for (final e in codes.entries) {
      final k = e.key.toLowerCase();
      if (!k.contains('humid') && !k.contains('rh')) continue;
      if (k.contains('set') || k.contains('periodic') || k.contains('sensitivity')) {
        continue;
      }
      final n = _asNum(e.value);
      if (n == null) continue;
      if (n > 1000) return (n / 100.0).clamp(0, 100);
      if (n > 100) return (n / 10.0).clamp(0, 100);
      return n.clamp(0, 100);
    }
    return null;
  }

  void _ensureConfigured() {
    if (_clientId.isEmpty || _secret.isEmpty) {
      throw StateError(
        'Tuya non configure : Access ID / Secret dans les reglages (:8080)',
      );
    }
  }

  Map<String, dynamic> _statusToMap(Map<String, dynamic> status) {
    final out = <String, dynamic>{};
    final result = status['result'];

    void addCode(String code, dynamic value) {
      if (code.isEmpty) return;
      out[code] = value;
    }

    if (result is List) {
      for (final item in result) {
        if (item is! Map) continue;
        addCode('${item['code'] ?? ''}', item['value']);
      }
    } else if (result is Map) {
      // Shadow / state : { properties: [ {code,value} ] } ou map directe.
      final props = result['properties'];
      if (props is List) {
        for (final item in props) {
          if (item is! Map) continue;
          addCode('${item['code'] ?? item['dp_id'] ?? ''}', item['value']);
        }
      } else if (props is Map) {
        for (final e in props.entries) {
          final v = e.value;
          if (v is Map && v.containsKey('value')) {
            addCode('${e.key}', v['value']);
          } else {
            addCode('${e.key}', v);
          }
        }
      }

      // Parfois les codes sont directement sous result.
      for (final e in result.entries) {
        final k = '${e.key}';
        if (k == 'properties' || k == 'id' || k == 'device_id') continue;
        if (e.value is Map || e.value is List) continue;
        if (!out.containsKey(k)) addCode(k, e.value);
      }
    }

    // Fallback : racine
    if (out.isEmpty) {
      final props = status['properties'];
      if (props is List) {
        for (final item in props) {
          if (item is! Map) continue;
          addCode('${item['code'] ?? ''}', item['value']);
        }
      }
    }
    return out;
  }

  DeviceLightState _parseLightState(Map<String, dynamic> codes) {
    var on = false;
    for (final code in _switchPreference) {
      if (codes.containsKey(code)) {
        on = codes[code] == true;
        break;
      }
    }
    if (!on) {
      for (final e in codes.entries) {
        final k = e.key.toLowerCase();
        if ((k.contains('switch') || k == 'power') && e.value is bool) {
          on = e.value as bool;
          break;
        }
      }
    }

    final hasColourV2 = codes.containsKey('colour_data_v2');
    final hasColour = codes.containsKey('colour_data');
    final hasBrightV2 = codes.containsKey('bright_value_v2');
    final hasBright = codes.containsKey('bright_value');

    var hue = 40.0;
    var sat = 0.6;
    var brightness = 0.7;

    if (hasBrightV2) {
      final v = _asNum(codes['bright_value_v2']);
      if (v != null) brightness = ((v - 10) / 990).clamp(0.0, 1.0);
    } else if (hasBright) {
      final v = _asNum(codes['bright_value']);
      if (v != null) brightness = ((v - 25) / 230).clamp(0.0, 1.0);
    }

    final colour = hasColourV2
        ? codes['colour_data_v2']
        : (hasColour ? codes['colour_data'] : null);
    final hsv = _parseColour(colour);
    if (hsv != null) {
      hue = hsv.$1;
      sat = hsv.$2;
      if (codes['work_mode'] == 'colour' || (!hasBrightV2 && !hasBright)) {
        brightness = hsv.$3;
      }
    }

    return DeviceLightState(
      on: on,
      brightness: brightness,
      hue: hue,
      saturation: sat,
      supportsColor: hasColourV2 || hasColour,
      supportsBrightness: hasBrightV2 || hasBright || hasColourV2 || hasColour,
      online: true,
    );
  }

  /// Retourne (h 0-360, s 0-1, v 0-1).
  (double, double, double)? _parseColour(dynamic raw) {
    if (raw == null) return null;
    Map<String, dynamic>? map;
    if (raw is Map) {
      map = Map<String, dynamic>.from(raw);
    } else if (raw is String) {
      final s = raw.trim();
      if (s.startsWith('{')) {
        try {
          final decoded = jsonDecode(s);
          if (decoded is Map) map = Map<String, dynamic>.from(decoded);
        } catch (_) {}
      } else if (RegExp(r'^[0-9a-fA-F]{12}$').hasMatch(s)) {
        // HHHHSSSSVVVV hex
        final h = int.parse(s.substring(0, 4), radix: 16);
        final sat = int.parse(s.substring(4, 8), radix: 16);
        final v = int.parse(s.substring(8, 12), radix: 16);
        return (
          h.toDouble().clamp(0, 360),
          (sat / 1000).clamp(0.0, 1.0),
          (v / 1000).clamp(0.0, 1.0),
        );
      }
    }
    if (map == null) return null;
    final h = _asNum(map['h']) ?? 0;
    final s = _asNum(map['s']) ?? 0;
    final v = _asNum(map['v']) ?? 0;
    final sMax = s > 255 ? 1000.0 : 255.0;
    final vMax = v > 255 ? 1000.0 : 255.0;
    return (
      h.clamp(0, 360),
      (s / sMax).clamp(0.0, 1.0),
      (v / vMax).clamp(0.0, 1.0),
    );
  }

  double? _asNum(dynamic v) {
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v);
    return null;
  }

  Future<String> _resolveSwitchCode(String deviceId, {String? base}) async {
    final cached = _switchCodeByDevice[deviceId];
    if (cached != null) return cached;

    try {
      final status = await _deviceStatus(deviceId, base: base);
      final codes = _statusToMap(status);
      _codesByDevice[deviceId] = codes;
      for (final code in _switchPreference) {
        if (codes.containsKey(code)) {
          _switchCodeByDevice[deviceId] = code;
          return code;
        }
      }
      for (final key in codes.keys) {
        final lower = key.toLowerCase();
        if (lower.contains('switch') ||
            lower == 'power' ||
            lower.contains('led')) {
          _switchCodeByDevice[deviceId] = key;
          return key;
        }
      }
    } catch (_) {}

    for (final code in _switchPreference) {
      try {
        await _sendCommands(deviceId, [
          {'code': code, 'value': true},
        ], base: base);
        await _sendCommands(deviceId, [
          {'code': code, 'value': false},
        ], base: base);
        _switchCodeByDevice[deviceId] = code;
        return code;
      } catch (_) {}
    }
    throw StateError(
      'Aucun code switch pour $deviceId (device pas lie au projet ?)',
    );
  }

  Future<void> _sendCommands(
    String deviceId,
    List<Map<String, dynamic>> commands, {
    String? base,
  }) async {
    final body = jsonEncode({'commands': commands});
    final paths = <String>[
      '/v1.0/iot-03/devices/$deviceId/commands',
      '/v1.0/devices/$deviceId/commands',
    ];
    Object? lastError;
    for (final path in paths) {
      try {
        final map = await _getJson('POST', path, body, base: base);
        if (map['success'] != true) {
          throw StateError('Commande: ${map['msg'] ?? map['code']}');
        }
        return;
      } catch (e) {
        lastError = e;
      }
    }
    throw StateError('$lastError');
  }

  /// Status device : shadow et/ou live selon [preferShadow] / [allowFallback].
  Future<Map<String, dynamic>> _deviceStatus(
    String deviceId, {
    String? base,
    bool preferShadow = false,
    bool allowFallback = true,
  }) async {
    final id = deviceId.trim();
    final live = <String>[
      '/v1.0/iot-03/devices/$id/status',
      '/v1.0/devices/$id/status',
    ];
    final shadow = <String>[
      '/v2.0/cloud/thing/$id/shadow/properties',
      '/v2.0/cloud/thing/$id/state',
    ];
    final List<String> paths;
    if (!allowFallback) {
      paths = preferShadow ? shadow : live;
    } else {
      paths = preferShadow ? [...shadow, ...live] : [...live, ...shadow];
    }
    Object? lastError;
    Map<String, dynamic>? bestEmpty;
    for (final path in paths) {
      try {
        final raw = await _getJson('GET', path, '', base: base);
        final codes = _statusToMap(raw);
        if (codes.isNotEmpty) {
          final times = _propertyTimes(raw);
          // Renvoie une enveloppe homogène pour _statusToMap côté appelant.
          return {
            'success': true,
            'result': [
              for (final e in codes.entries)
                {
                  'code': e.key,
                  'value': e.value,
                  if (times[e.key] != null) 'time': times[e.key],
                },
            ],
            '_source': path,
          };
        }
        bestEmpty ??= raw;
      } catch (e) {
        lastError = e;
      }
    }
    if (bestEmpty != null) return bestEmpty;
    throw StateError('$lastError');
  }

  Future<Map<String, dynamic>> _deviceInfo(
    String deviceId, {
    String? base,
  }) async {
    final id = deviceId.trim();
    final paths = <String>[
      '/v1.0/iot-03/devices/$id',
      '/v1.0/devices/$id',
      '/v2.0/cloud/thing/$id',
    ];
    Object? lastError;
    for (final path in paths) {
      try {
        return await _getJson('GET', path, '', base: base);
      } catch (e) {
        lastError = e;
      }
    }
    throw StateError('$lastError');
  }

  Future<Map<String, dynamic>> _getJson(
    String method,
    String path,
    String body, {
    String? base,
  }) async {
    final root = base ?? _base;
    final token = await _accessToken(base: root);
    final uri = Uri.parse('$root$path');
    final headers = _signedHeaders(
      method: method,
      path: path,
      body: body,
      accessToken: token,
    );
    late http.Response response;
    if (method == 'GET') {
      response = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 15));
    } else {
      response = await http
          .post(uri, headers: headers, body: body)
          .timeout(const Duration(seconds: 15));
    }
    late Map<String, dynamic> map;
    try {
      map = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      throw StateError('HTTP ${response.statusCode}: ${response.body}');
    }
    if (response.statusCode >= 400 || map['success'] == false) {
      throw StateError(
        '${map['code'] ?? response.statusCode}: ${map['msg'] ?? response.body}',
      );
    }
    return map;
  }

  Future<String> _accessToken({String? base, bool force = false}) async {
    final now = DateTime.now();
    if (!force &&
        _token != null &&
        _tokenExpiry != null &&
        _tokenExpiry!.isAfter(now.add(const Duration(minutes: 2)))) {
      return _token!;
    }

    final root = base ?? _base;
    const path = '/v1.0/token?grant_type=1';
    final uri = Uri.parse('$root$path');
    final headers = _signedHeaders(
      method: 'GET',
      path: path,
      body: '',
      accessToken: '',
    );
    final response =
        await http.get(uri, headers: headers).timeout(const Duration(seconds: 15));
    final map = jsonDecode(response.body) as Map<String, dynamic>;
    if (map['success'] != true) {
      throw StateError(
        'Token: ${map['code'] ?? ''} ${map['msg'] ?? response.body}',
      );
    }
    final result = map['result'] as Map<String, dynamic>;
    _token = result['access_token'] as String;
    final expire = (result['expire_time'] as num?)?.toInt() ?? 7200;
    _tokenExpiry = now.add(Duration(seconds: expire));
    return _token!;
  }

  Map<String, String> _signedHeaders({
    required String method,
    required String path,
    required String body,
    required String accessToken,
  }) {
    final t = DateTime.now().toUtc().millisecondsSinceEpoch.toString();
    final contentHash = sha256.convert(utf8.encode(body)).toString();
    final stringToSign = '$method\n$contentHash\n\n$path';
    final toSign = accessToken.isEmpty
        ? '$_clientId$t$stringToSign'
        : '$_clientId$accessToken$t$stringToSign';
    final digest = Hmac(sha256, utf8.encode(_secret)).convert(utf8.encode(toSign));
    final sign = digest.toString().toUpperCase();

    return {
      'client_id': _clientId,
      'sign': sign,
      'sign_method': 'HMAC-SHA256',
      't': t,
      'lang': 'en',
      'Content-Type': 'application/json',
      if (accessToken.isNotEmpty) 'access_token': accessToken,
    };
  }
}
