import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Pont vers Zigbee2MQTT via `zigbee_ctl.py` (Mosquitto local).
class ZigbeeService {
  ZigbeeService();

  static const scriptCandidates = [
    '/opt/salon/zigbee_ctl.py',
    'pi/zigbee_ctl.py',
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
    return null;
  }

  Future<Map<String, dynamic>> _run(List<String> args) async {
    final script = await _resolveScript();
    if (script == null) {
      return {
        'ok': false,
        'phase': 'not_installed',
        'hint':
            'Zigbee pas encore installé sur le Pi (install-zigbee.sh).',
        'error': 'zigbee_ctl.py introuvable',
      };
    }
    try {
      final proc = await Process.run(
        'python3',
        [script, ...args],
        runInShell: false,
      ).timeout(const Duration(seconds: 12));
      final raw = '${proc.stdout}'.trim();
      if (raw.isEmpty) {
        return {
          'ok': false,
          'phase': 'error',
          'hint': 'Pas de réponse du script Zigbee.',
          'error': '${proc.stderr}'.trim(),
        };
      }
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) {
        return decoded.map((k, v) => MapEntry(k.toString(), v));
      }
      return {'ok': false, 'error': 'réponse invalide', 'phase': 'error'};
    } on TimeoutException {
      return {
        'ok': false,
        'phase': 'error',
        'hint': 'Timeout — Mosquitto / Zigbee2MQTT lent.',
        'error': 'timeout',
      };
    } catch (e) {
      return {
        'ok': false,
        'phase': 'error',
        'hint': 'Erreur Zigbee.',
        'error': '$e',
      };
    }
  }

  Future<ZigbeeStatus> status() async {
    final m = await _run(const ['status']);
    return ZigbeeStatus.fromJson(m);
  }

  Future<List<ZigbeeDevice>> devices() async {
    final m = await _run(const ['devices']);
    final list = m['devices'];
    if (list is! List) return const [];
    return list
        .whereType<Map>()
        .map((e) => ZigbeeDevice.fromJson(
              e.map((k, v) => MapEntry(k.toString(), v)),
            ))
        .toList();
  }

  Future<bool> permitJoin({int seconds = 120}) async {
    final m = await _run(['permit-join', '$seconds']);
    return m['ok'] == true;
  }

  Future<bool> permitJoinOff() async {
    final m = await _run(const ['permit-join-off']);
    return m['ok'] == true;
  }

  Future<bool> restart() async {
    final m = await _run(const ['restart']);
    return m['ok'] == true;
  }
}

class ZigbeeStatus {
  const ZigbeeStatus({
    required this.ok,
    required this.phase,
    required this.hint,
    required this.donglePresent,
    required this.donglePort,
    required this.mosquitto,
    required this.zigbee2mqtt,
    required this.bridge,
    required this.permitJoin,
    required this.deviceCount,
    required this.lux,
    required this.luxBattery,
    required this.luxName,
    this.error,
  });

  final bool ok;
  final String phase;
  final String hint;
  final bool donglePresent;
  final String? donglePort;
  final bool mosquitto;
  final String zigbee2mqtt;
  final String? bridge;
  final bool? permitJoin;
  final int deviceCount;
  final double? lux;
  final double? luxBattery;
  final String? luxName;
  final String? error;

  bool get ready => phase == 'ready' && bridge == 'online';
  bool get waitingDongle =>
      phase == 'missing_dongle' || phase == 'waiting_dongle';

  factory ZigbeeStatus.fromJson(Map<String, dynamic> json) {
    final dongle = json['dongle'];
    final lux = json['lux_sensor'];
    bool donglePresent = false;
    String? port;
    if (dongle is Map) {
      donglePresent = dongle['present'] == true;
      final p = dongle['port'];
      if (p != null) port = '$p';
    }
    double? luxVal;
    double? bat;
    String? luxName;
    if (lux is Map) {
      final l = lux['lux'];
      if (l is num) luxVal = l.toDouble();
      final b = lux['battery'];
      if (b is num) bat = b.toDouble();
      luxName = lux['friendly_name']?.toString();
    }
    return ZigbeeStatus(
      ok: json['ok'] == true,
      phase: '${json['phase'] ?? 'unknown'}',
      hint: '${json['hint'] ?? ''}',
      donglePresent: donglePresent,
      donglePort: port,
      mosquitto: json['mosquitto'] == true,
      zigbee2mqtt: '${json['zigbee2mqtt'] ?? 'unknown'}',
      bridge: json['bridge']?.toString(),
      permitJoin: json['permit_join'] is bool ? json['permit_join'] as bool : null,
      deviceCount: json['device_count'] is num
          ? (json['device_count'] as num).round()
          : 0,
      lux: luxVal,
      luxBattery: bat,
      luxName: luxName,
      error: json['error']?.toString(),
    );
  }

  static const empty = ZigbeeStatus(
    ok: false,
    phase: 'unknown',
    hint: '',
    donglePresent: false,
    donglePort: null,
    mosquitto: false,
    zigbee2mqtt: 'unknown',
    bridge: null,
    permitJoin: null,
    deviceCount: 0,
    lux: null,
    luxBattery: null,
    luxName: null,
  );
}

class ZigbeeDevice {
  const ZigbeeDevice({
    required this.friendlyName,
    required this.ieee,
    required this.type,
    required this.model,
    required this.vendor,
    required this.description,
  });

  final String friendlyName;
  final String ieee;
  final String type;
  final String model;
  final String vendor;
  final String description;

  factory ZigbeeDevice.fromJson(Map<String, dynamic> json) {
    return ZigbeeDevice(
      friendlyName: '${json['friendly_name'] ?? ''}',
      ieee: '${json['ieee'] ?? ''}',
      type: '${json['type'] ?? ''}',
      model: '${json['model'] ?? ''}',
      vendor: '${json['vendor'] ?? ''}',
      description: '${json['description'] ?? ''}',
    );
  }
}
