import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// Historique température salon (14 j) pour tendance, courbe et rapports.
class ClimateHistoryStore {
  ClimateHistoryStore();

  static const _maxAge = Duration(days: 14);
  static const _minGap = Duration(minutes: 8);

  final List<ClimateSample> _samples = [];
  bool _loaded = false;

  static File _file() {
    if (!kIsWeb && Platform.isLinux) {
      return File('/var/lib/salon/climate_history.json');
    }
    return File('climate_history.json');
  }

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final f = _file();
      if (!await f.exists()) return;
      final raw = jsonDecode(await f.readAsString());
      if (raw is! List) return;
      for (final e in raw) {
        if (e is! Map) continue;
        final t = DateTime.tryParse('${e['at']}');
        final temp = (e['temp'] as num?)?.toDouble();
        if (t == null || temp == null) continue;
        _samples.add(
          ClimateSample(
            at: t,
            temp: temp,
            humidity: (e['humidity'] as num?)?.toDouble(),
          ),
        );
      }
      _prune();
    } catch (_) {}
  }

  /// Recharge depuis le disque (rapports / API hors UI).
  Future<void> reloadFromDisk() async {
    _loaded = false;
    _samples.clear();
    await ensureLoaded();
  }

  Future<void> record(double temp, {double? humidity}) async {
    await ensureLoaded();
    final now = DateTime.now();
    if (_samples.isNotEmpty) {
      final last = _samples.last;
      if (now.difference(last.at) < _minGap &&
          (last.temp - temp).abs() < 0.15) {
        return;
      }
    }
    _samples.add(ClimateSample(at: now, temp: temp, humidity: humidity));
    _prune();
    try {
      final f = _file();
      await f.parent.create(recursive: true);
      await f.writeAsString(
        jsonEncode(_samples.map((s) => s.toJson()).toList()),
      );
    } catch (_) {}
  }

  void _prune() {
    final cut = DateTime.now().subtract(_maxAge);
    _samples.removeWhere((s) => s.at.isBefore(cut));
  }

  List<ClimateSample> get samples {
    _prune();
    return List.unmodifiable(_samples);
  }

  List<ClimateSample> samplesSince(Duration lookback) {
    _prune();
    final cut = DateTime.now().subtract(lookback);
    return _samples.where((s) => !s.at.isBefore(cut)).toList();
  }

  /// Tendance vs ~1 h : 1 = monte, -1 = descend, 0 = stable / inconnu.
  int trend({Duration lookback = const Duration(hours: 1)}) {
    if (_samples.length < 2) return 0;
    final now = DateTime.now();
    final target = now.subtract(lookback);
    ClimateSample? old;
    for (final s in _samples) {
      if (s.at.isAfter(target)) break;
      old = s;
    }
    old ??= _samples.first;
    final latest = _samples.last;
    final delta = latest.temp - old.temp;
    if (delta > 0.3) return 1;
    if (delta < -0.3) return -1;
    return 0;
  }

  List<double> sparkline({
    int points = 24,
    Duration lookback = const Duration(hours: 24),
  }) {
    final window = samplesSince(lookback);
    if (window.isEmpty) return const [];
    if (window.length == 1) return [window.first.temp];
    final out = <double>[];
    final start = window.first.at;
    final end = window.last.at;
    final span = math.max(1, end.difference(start).inSeconds);
    for (var i = 0; i < points; i++) {
      final t = start.add(Duration(seconds: (span * i / (points - 1)).round()));
      ClimateSample? best;
      for (final s in window) {
        if (best == null ||
            (s.at.difference(t).abs() < best.at.difference(t).abs())) {
          best = s;
        }
      }
      out.add(best!.temp);
    }
    return out;
  }

  ({double min, double max, double avg})? statsFor(Duration lookback) {
    final window = samplesSince(lookback);
    if (window.isEmpty) return null;
    var minT = window.first.temp;
    var maxT = window.first.temp;
    var sum = 0.0;
    for (final s in window) {
      minT = math.min(minT, s.temp);
      maxT = math.max(maxT, s.temp);
      sum += s.temp;
    }
    return (min: minT, max: maxT, avg: sum / window.length);
  }

  /// Min / max du jour civil (fuseau local).
  ({double min, double max})? dayMinMax([DateTime? day]) {
    _prune();
    if (_samples.isEmpty) return null;
    final d = day ?? DateTime.now();
    final start = DateTime(d.year, d.month, d.day);
    final end = start.add(const Duration(days: 1));
    double? minT;
    double? maxT;
    for (final s in _samples) {
      if (s.at.isBefore(start) || !s.at.isBefore(end)) continue;
      minT = minT == null ? s.temp : math.min(minT, s.temp);
      maxT = maxT == null ? s.temp : math.max(maxT, s.temp);
    }
    if (minT == null || maxT == null) return null;
    return (min: minT, max: maxT);
  }
}

class ClimateSample {
  const ClimateSample({
    required this.at,
    required this.temp,
    this.humidity,
  });

  final DateTime at;
  final double temp;
  final double? humidity;

  Map<String, dynamic> toJson() => {
        'at': at.toIso8601String(),
        'temp': temp,
        if (humidity != null) 'humidity': humidity,
      };
}
