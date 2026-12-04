import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../models.dart';

class WeatherService {
  static const lausanneLat = 46.5191;
  static const lausanneLon = 6.6335;

  Future<WeatherSnapshot> fetch(AppConfig config) {
    return fetchPlace(
      latitude: config.latitude,
      longitude: config.longitude,
      timezone: config.timezone,
      placeName: _guessPlaceName(config.latitude, config.longitude),
    );
  }

  Future<WeatherSnapshot> fetchPlace({
    required double latitude,
    required double longitude,
    required String timezone,
    String? placeName,
  }) async {
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': '$latitude',
      'longitude': '$longitude',
      'current':
          'temperature_2m,weather_code,wind_speed_10m,relative_humidity_2m,precipitation',
      'hourly':
          'precipitation,precipitation_probability,weather_code,temperature_2m,wind_speed_10m',
      'daily': 'weather_code,temperature_2m_max,temperature_2m_min',
      'timezone': timezone,
      'forecast_days': '8',
    });
    final response = await http.get(uri).timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      throw HttpException('Météo ${response.statusCode}');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final current = data['current'] as Map<String, dynamic>;
    final daily = data['daily'] as Map<String, dynamic>;
    final hourly = data['hourly'] as Map<String, dynamic>?;
    final maxList = daily['temperature_2m_max'] as List;
    final minList = daily['temperature_2m_min'] as List;
    final codeList = daily['weather_code'] as List;
    final timeList = daily['time'] as List? ?? const [];

    final days = <WeatherDay>[];
    for (var i = 0; i < maxList.length; i++) {
      DateTime day;
      if (i < timeList.length) {
        day = DateTime.tryParse('${timeList[i]}') ??
            DateTime.now().add(Duration(days: i));
      } else {
        day = DateTime.now().add(Duration(days: i));
      }
      days.add(
        WeatherDay(
          date: day,
          code: (codeList[i] as num).toInt(),
          maxTemp: (maxList[i] as num).toDouble(),
          minTemp: (minList[i] as num).toDouble(),
        ),
      );
    }

    final hours = _parseUpcomingHours(hourly, limit: 24);
    final precipProbNow = hours.isNotEmpty ? hours.first.precipProb : null;

    final code = (current['weather_code'] as num).toInt();
    final precipNow = (current['precipitation'] as num?)?.toDouble() ?? 0;
    final raining = _isRainCode(code) || precipNow >= 0.1;
    final rainEnds = raining ? _rainEndsAt(hourly) : null;

    return WeatherSnapshot(
      temperature: (current['temperature_2m'] as num).toDouble(),
      code: code,
      windKmh: (current['wind_speed_10m'] as num).toDouble(),
      maxTemp: (maxList.first as num).toDouble(),
      minTemp: (minList.first as num).toDouble(),
      humidity: (current['relative_humidity_2m'] as num?)?.toDouble(),
      precipProb: precipProbNow,
      tomorrowCode: codeList.length > 1 ? (codeList[1] as num).toInt() : null,
      tomorrowMax: maxList.length > 1 ? (maxList[1] as num).toDouble() : null,
      tomorrowMin: minList.length > 1 ? (minList[1] as num).toDouble() : null,
      days: days,
      hours: hours,
      placeName: placeName,
      isRaining: raining,
      rainEndsAt: rainEnds,
    );
  }

  static List<WeatherHour> _parseUpcomingHours(
    Map<String, dynamic>? hourly, {
    int limit = 24,
  }) {
    if (hourly == null) return const [];
    final times = hourly['time'] as List? ?? const [];
    final temps = hourly['temperature_2m'] as List? ?? const [];
    final codes = hourly['weather_code'] as List? ?? const [];
    final precip = hourly['precipitation'] as List? ?? const [];
    final probs = hourly['precipitation_probability'] as List? ?? const [];
    final winds = hourly['wind_speed_10m'] as List? ?? const [];
    final now = DateTime.now();
    final out = <WeatherHour>[];
    for (var i = 0; i < times.length && out.length < limit; i++) {
      final t = DateTime.tryParse('${times[i]}');
      if (t == null || t.isBefore(now.subtract(const Duration(minutes: 20)))) {
        continue;
      }
      out.add(
        WeatherHour(
          time: t,
          code: i < codes.length ? (codes[i] as num).toInt() : 0,
          temperature:
              i < temps.length ? (temps[i] as num).toDouble() : 0,
          precipMm:
              i < precip.length ? (precip[i] as num?)?.toDouble() ?? 0 : 0,
          precipProb:
              i < probs.length ? (probs[i] as num?)?.toDouble() ?? 0 : 0,
          windKmh:
              i < winds.length ? (winds[i] as num?)?.toDouble() ?? 0 : 0,
        ),
      );
    }
    return out;
  }

  static bool _isRainCode(int code) {
    // Bruine, pluie, averses, orage (WMO Open-Meteo).
    return (code >= 51 && code <= 67) ||
        (code >= 80 && code <= 82) ||
        (code >= 95 && code <= 99);
  }

  static DateTime? _rainEndsAt(Map<String, dynamic>? hourly) {
    if (hourly == null) return null;
    final times = hourly['time'] as List? ?? const [];
    final precip = hourly['precipitation'] as List? ?? const [];
    final codes = hourly['weather_code'] as List? ?? const [];
    final now = DateTime.now();
    for (var i = 0; i < times.length; i++) {
      final t = DateTime.tryParse('${times[i]}');
      if (t == null || t.isBefore(now)) continue;
      final p = i < precip.length ? (precip[i] as num?)?.toDouble() ?? 0 : 0;
      final c = i < codes.length ? (codes[i] as num?)?.toInt() ?? 0 : 0;
      final wet = p >= 0.1 || _isRainCode(c);
      if (!wet) return t;
    }
    return null;
  }

  static String _guessPlaceName(double lat, double lon) {
    if ((lat - 46.6921).abs() < 0.05 && (lon - 6.7085).abs() < 0.05) {
      return 'Bercher';
    }
    if ((lat - lausanneLat).abs() < 0.08 && (lon - lausanneLon).abs() < 0.08) {
      return 'Lausanne';
    }
    return '${lat.toStringAsFixed(2)}, ${lon.toStringAsFixed(2)}';
  }

  static String rainEndLabel(WeatherSnapshot w, {DateTime? now}) {
    if (!w.isRaining) return '';
    final end = w.rainEndsAt;
    if (end == null) return 'Pluie — fin incertaine';
    final n = now ?? DateTime.now();
    final mins = end.difference(n).inMinutes;
    if (mins <= 0) return 'Pluie bientôt finie';
    if (mins < 60) return 'Pluie — arrêt dans ~$mins min';
    final h = mins ~/ 60;
    final m = mins % 60;
    if (m < 10) return 'Pluie — arrêt dans ~${h}h';
    return 'Pluie — arrêt dans ~${h}h${m.toString().padLeft(2, '0')}';
  }
}

class HttpException implements Exception {
  HttpException(this.message);
  final String message;
  @override
  String toString() => message;
}

class WeatherLabels {
  /// Conseil vestimentaire court pour le bandeau du jour.
  static String clothingTip(WeatherSnapshot? w) {
    if (w == null) return 'Météo en cours…';
    final t = w.temperature;
    final code = w.code;
    final wind = w.windKmh;
    if (code >= 61 && code <= 99) return 'Parapluie conseillé';
    if (code >= 51 && code <= 67) return 'Veste légère · risque d’averse';
    if (t <= 2) return 'Manteau chaud · gants';
    if (t <= 8) return 'Manteau ou doudoune';
    if (t <= 14) {
      return wind >= 25 ? 'Veste + vent frais' : 'Veste recommandée';
    }
    if (t <= 20) {
      return wind >= 30 ? 'Pull léger · vent' : 'Pull ou chemise';
    }
    if (t <= 26) return code <= 2 ? 'T-shirt suffit' : 'T-shirt + couche légère';
    return 'Léger · hydrate-toi';
  }

  static String phrase(int code) {
    if (code == 0) return 'Ciel clair';
    if (code <= 3) return 'Nuages épars';
    if (code <= 48) return 'Brouillard';
    if (code <= 57) return 'Bruine';
    if (code <= 67) return 'Pluie';
    if (code <= 77) return 'Neige';
    if (code <= 82) return 'Averses';
    if (code <= 99) return 'Orage';
    return 'Variable';
  }

  static IconData icon(int code) {
    if (code == 0) return Icons.wb_sunny_rounded;
    if (code <= 3) return Icons.wb_cloudy_rounded;
    if (code <= 48) return Icons.cloud_rounded;
    if (code <= 67) return Icons.water_drop_rounded;
    if (code <= 77) return Icons.ac_unit_rounded;
    if (code <= 82) return Icons.grain_rounded;
    if (code <= 99) return Icons.thunderstorm_rounded;
    return Icons.cloud_rounded;
  }
}
