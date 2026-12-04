import 'dart:convert';
import 'dart:io';

import '../models.dart';
import 'commute_service.dart';

/// Brief du matin poussé par un script externe (ou généré localement en fallback).
class MorningBrief {
  const MorningBrief({
    required this.date,
    this.context = 'off',
    this.destination,
    this.startAt,
    this.leaveAt,
    this.travelMinutes,
    this.traffic,
    this.marginMinutes = 10,
    this.emails = const [],
    this.agenda = const [],
    this.weatherLabel,
    this.weatherTemp,
    this.note,
    this.updatedAt,
  });

  /// Jour du brief `YYYY-MM-DD`.
  final String date;

  /// `ecole` | `travail` | `off`
  final String context;
  final String? destination;
  final String? startAt;
  final String? leaveAt;
  final int? travelMinutes;
  final String? traffic;
  final int marginMinutes;
  final List<BriefEmail> emails;
  final List<String> agenda;
  final String? weatherLabel;
  final double? weatherTemp;
  final String? note;
  final DateTime? updatedAt;

  bool get isSchool => context == 'ecole';
  bool get isWork => context == 'travail';

  String get contextLabel {
    switch (context) {
      case 'ecole':
        return 'École';
      case 'travail':
        return 'Swisscom';
      default:
        return 'Journée libre';
    }
  }

  factory MorningBrief.fromJson(Map<String, dynamic> json) {
    final emailsJson = json['emails'] as List<dynamic>? ?? const [];
    final agendaJson = json['agenda'] as List<dynamic>? ?? const [];
    final weather = json['weather'];
    String? wLabel;
    double? wTemp;
    if (weather is Map) {
      wLabel = weather['label']?.toString() ?? weather['phrase']?.toString();
      final t = weather['temp'] ?? weather['temperature'];
      if (t is num) wTemp = t.toDouble();
    } else {
      wLabel = json['weatherLabel']?.toString();
      final t = json['weatherTemp'];
      if (t is num) wTemp = t.toDouble();
    }
    DateTime? updated;
    final rawUpdated = json['updatedAt']?.toString();
    if (rawUpdated != null && rawUpdated.isNotEmpty) {
      updated = DateTime.tryParse(rawUpdated);
    }
    return MorningBrief(
      date: json['date']?.toString() ?? _todayKey(),
      context: (json['context']?.toString() ?? 'off').toLowerCase(),
      destination: json['destination']?.toString(),
      startAt: json['startAt']?.toString() ?? json['start']?.toString(),
      leaveAt: json['leaveAt']?.toString() ?? json['leave']?.toString(),
      travelMinutes: (json['travelMinutes'] as num?)?.toInt(),
      traffic: json['traffic']?.toString(),
      marginMinutes: (json['marginMinutes'] as num?)?.toInt() ?? 10,
      emails: emailsJson
          .whereType<Map>()
          .map((e) => BriefEmail.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      agenda: agendaJson.map((e) => '$e').where((s) => s.trim().isNotEmpty).toList(),
      weatherLabel: wLabel,
      weatherTemp: wTemp,
      note: json['note']?.toString(),
      updatedAt: updated,
    );
  }

  Map<String, dynamic> toJson() => {
        'date': date,
        'context': context,
        'destination': destination,
        'startAt': startAt,
        'leaveAt': leaveAt,
        'travelMinutes': travelMinutes,
        'traffic': traffic,
        'marginMinutes': marginMinutes,
        'emails': emails.map((e) => e.toJson()).toList(),
        'agenda': agenda,
        'weather': {
          if (weatherTemp != null) 'temp': weatherTemp,
          if (weatherLabel != null) 'label': weatherLabel,
        },
        if (note != null) 'note': note,
        if (updatedAt != null) 'updatedAt': updatedAt!.toUtc().toIso8601String(),
      };

  static String _todayKey([DateTime? now]) {
    final n = now ?? DateTime.now();
    final m = n.month.toString().padLeft(2, '0');
    final d = n.day.toString().padLeft(2, '0');
    return '${n.year}-$m-$d';
  }
}

class BriefEmail {
  const BriefEmail({required this.title, this.from});

  final String title;
  final String? from;

  factory BriefEmail.fromJson(Map<String, dynamic> json) {
    return BriefEmail(
      title: json['title']?.toString() ??
          json['subject']?.toString() ??
          'Sans objet',
      from: json['from']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'title': title,
        if (from != null) 'from': from,
      };
}

class BriefStore {
  static File file() {
    final fromEnv = Platform.environment['SALON_BRIEF'];
    if (fromEnv != null && fromEnv.isNotEmpty) return File(fromEnv);
    final home = Platform.environment['HOME'];
    if (home != null && home.isNotEmpty) {
      return File('$home/brief.json');
    }
    return File('${Directory.current.path}/brief.json');
  }

  static File shownFile() {
    final brief = file();
    return File('${brief.parent.path}/brief-shown.json');
  }

  static Future<MorningBrief?> load() async {
    final f = file();
    if (!await f.exists()) return null;
    try {
      final map = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      return MorningBrief.fromJson(map);
    } catch (_) {
      return null;
    }
  }

  static Future<void> save(MorningBrief brief) async {
    final f = file();
    await f.parent.create(recursive: true);
    final withTs = MorningBrief.fromJson({
      ...brief.toJson(),
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
    });
    const encoder = JsonEncoder.withIndent('  ');
    await f.writeAsString('${encoder.convert(withTs.toJson())}\n');
  }

  static Future<String?> lastShownDate() async {
    final f = shownFile();
    if (!await f.exists()) return null;
    try {
      final map = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      return map['date']?.toString();
    } catch (_) {
      return null;
    }
  }

  static Future<void> markShown(DateTime now) async {
    final f = shownFile();
    await f.parent.create(recursive: true);
    await f.writeAsString(
      '${jsonEncode({
            'date': MorningBrief._todayKey(now),
            'shownAt': now.toUtc().toIso8601String(),
          })}\n',
    );
  }

  /// Brief local si rien n'a été poussé (planning manuel + calendrier + météo).
  static MorningBrief buildLocalFallback({
    required AppConfig config,
    required List<CalendarEvent> events,
    WeatherSnapshot? weather,
    DateTime? now,
    int? travelMinutes,
  }) {
    final n = now ?? DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    final todays = events.where((e) {
      final d = DateTime(e.start.year, e.start.month, e.start.day);
      return d == today || (e.allDay && !e.start.isBefore(today));
    }).toList()
      ..sort((a, b) => a.start.compareTo(b.start));

    final context = config.contextForDate(n);
    final destination = config.destinationForContext(context);
    final startAt = config.startAtForContext(context);
    final margin = config.commuteMarginMinutes;
    final travel = travelMinutes;
    final leaveAt = (startAt != null && travel != null)
        ? CommuteService.leaveAtFrom(
            startAt: startAt,
            travelMinutes: travel,
            marginMinutes: margin,
            now: n,
          )
        : null;

    return MorningBrief(
      date: MorningBrief._todayKey(n),
      context: context,
      destination: destination,
      startAt: startAt,
      leaveAt: leaveAt,
      travelMinutes: destination == null ? null : travel,
      traffic: destination == null
          ? null
          : (travel == null ? null : 'osm'),
      marginMinutes: margin,
      emails: const [],
      agenda: todays
          .take(5)
          .map((e) {
            if (e.allDay) return 'Journée · ${e.title}';
            final hm =
                '${e.start.hour.toString().padLeft(2, '0')}:${e.start.minute.toString().padLeft(2, '0')}';
            return '$hm · ${e.title}';
          })
          .toList(),
      weatherLabel: weather == null
          ? null
          : '${weather.temperature.round()}° · ${_phrase(weather.code)} · vent ${weather.windKmh.round()} km/h',
      weatherTemp: weather?.temperature,
      note: context == 'off'
          ? 'Jour off (réglages → Brief matin).'
          : (travel == null
              ? 'Trajet via OSRM dès que disponible (ou refresh).'
              : 'Trajet OpenStreetMap / OSRM (sans trafic live).'),
      updatedAt: DateTime.now(),
    );
  }

  static String _phrase(int code) {
    if (code == 0) return 'Ciel clair';
    if (code <= 3) return 'Nuages';
    if (code <= 67) return 'Pluie';
    if (code <= 77) return 'Neige';
    if (code <= 99) return 'Orage';
    return 'Variable';
  }
}
