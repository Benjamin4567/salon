import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models.dart';

/// Sonde HTTP des services internes (Scan to mail, etc.).
class ServiceMonitor extends ChangeNotifier {
  ServiceMonitor._();
  static final ServiceMonitor instance = ServiceMonitor._();

  List<MonitoredService> _config = const [];
  final Map<String, ServiceProbeResult> _results = {};
  final Set<String> _simulatedDown = {};
  bool _probing = false;

  List<ServiceProbeResult> get statuses {
    final out = <ServiceProbeResult>[];
    for (final s in _config) {
      if (!s.enabled) continue;
      final base = _results[s.id] ??
          ServiceProbeResult(
            id: s.id,
            name: s.name,
            url: s.url,
            icon: s.icon,
            description: s.description,
            up: true,
            checkedAt: null,
          );
      out.add(
        base.copyWith(
          name: s.name,
          url: s.url,
          icon: s.icon,
          description: s.description,
          simulatedDown: _simulatedDown.contains(s.id),
        ),
      );
    }
    return out;
  }

  List<ServiceProbeResult> get downServices =>
      statuses.where((s) => !s.effectiveUp).toList();

  bool get hasDown => downServices.isNotEmpty;

  List<String> get downNames =>
      downServices.map((s) => s.name.trim()).where((n) => n.isNotEmpty).toList();

  /// Noms des services down, séparés (pour bandeau / API).
  String? get downSummary {
    final names = downNames;
    if (names.isEmpty) return null;
    if (names.length == 1) return '${names.first} indisponible';
    if (names.length == 2) return '${names[0]} et ${names[1]} indisponibles';
    return '${names.take(names.length - 1).join(', ')} et ${names.last} indisponibles';
  }

  void updateConfig(AppConfig config) {
    _config = List<MonitoredService>.from(config.monitoredServices);
    // Drop stale simulate flags / results for removed ids.
    final ids = _config.map((e) => e.id).toSet();
    _simulatedDown.removeWhere((id) => !ids.contains(id));
    _results.removeWhere((id, _) => !ids.contains(id));
    notifyListeners();
  }

  void setSimulatedDown(String id, bool down) {
    if (down) {
      _simulatedDown.add(id);
    } else {
      _simulatedDown.remove(id);
    }
    notifyListeners();
  }

  void clearAllSimulations() {
    if (_simulatedDown.isEmpty) return;
    _simulatedDown.clear();
    notifyListeners();
  }

  Future<List<ServiceProbeResult>> probeAll() async {
    if (_probing) return statuses;
    _probing = true;
    try {
      for (final s in _config) {
        if (!s.enabled) continue;
        final result = await _probeOne(s);
        _results[s.id] = result;
      }
      notifyListeners();
      return statuses;
    } finally {
      _probing = false;
    }
  }

  Future<ServiceProbeResult> _probeOne(MonitoredService s) async {
    final started = DateTime.now();
    final client = http.Client();
    try {
      final uri = Uri.parse(s.url);
      // Ne pas suivre les redirects : Scan to mail répond 302 → /login
      // (page lente) ; suivre la chaîne dépasse le timeout alors que le
      // service est bien UP.
      final req = http.Request('GET', uri)
        ..headers['User-Agent'] = 'salon-pi/service-monitor'
        ..followRedirects = false;
      final streamed =
          await client.send(req).timeout(const Duration(seconds: 5));
      await streamed.stream.drain<void>();
      final ms = DateTime.now().difference(started).inMilliseconds;
      final code = streamed.statusCode;
      final up = code >= 200 && code < 500;
      return ServiceProbeResult(
        id: s.id,
        name: s.name,
        url: s.url,
        icon: s.icon,
        description: s.description,
        up: up,
        latencyMs: ms,
        statusCode: code,
        error: up ? null : 'HTTP $code',
        checkedAt: DateTime.now(),
      );
    } catch (e) {
      return ServiceProbeResult(
        id: s.id,
        name: s.name,
        url: s.url,
        icon: s.icon,
        description: s.description,
        up: false,
        latencyMs: DateTime.now().difference(started).inMilliseconds,
        error: e.toString().replaceFirst('Exception: ', ''),
        checkedAt: DateTime.now(),
      );
    } finally {
      client.close();
    }
  }

  Map<String, dynamic> toJson() => {
        'ok': true,
        'hasDown': hasDown,
        'summary': downSummary,
        'services': statuses.map((s) => s.toJson()).toList(),
        'simulatedIds': _simulatedDown.toList(),
      };
}

class ServiceProbeResult {
  const ServiceProbeResult({
    required this.id,
    required this.name,
    required this.url,
    required this.up,
    this.icon = 'dns',
    this.description = '',
    this.latencyMs,
    this.statusCode,
    this.error,
    this.checkedAt,
    this.simulatedDown = false,
  });

  final String id;
  final String name;
  final String url;
  final String icon;
  final String description;
  final bool up;
  final int? latencyMs;
  final int? statusCode;
  final String? error;
  final DateTime? checkedAt;
  final bool simulatedDown;

  bool get effectiveUp => up && !simulatedDown;

  ServiceProbeResult copyWith({
    String? name,
    String? url,
    String? icon,
    String? description,
    bool? up,
    int? latencyMs,
    int? statusCode,
    String? error,
    DateTime? checkedAt,
    bool? simulatedDown,
  }) {
    return ServiceProbeResult(
      id: id,
      name: name ?? this.name,
      url: url ?? this.url,
      icon: icon ?? this.icon,
      description: description ?? this.description,
      up: up ?? this.up,
      latencyMs: latencyMs ?? this.latencyMs,
      statusCode: statusCode ?? this.statusCode,
      error: error ?? this.error,
      checkedAt: checkedAt ?? this.checkedAt,
      simulatedDown: simulatedDown ?? this.simulatedDown,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'url': url,
        'icon': icon,
        'description': description,
        'up': up,
        'effectiveUp': effectiveUp,
        'simulatedDown': simulatedDown,
        'latencyMs': latencyMs,
        'statusCode': statusCode,
        'error': error,
        'checkedAt': checkedAt?.toIso8601String(),
      };
}
