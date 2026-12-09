/// État Roomba poussé par Home Assistant → bandeau / fiche détail.
class RoombaStatus {
  const RoombaStatus({
    this.batteryPercent,
    this.binFull = false,
    this.charging = false,
    this.state = '',
    this.name = 'Roomba',
    this.batteryCycles,
    this.avgMissionMin,
    this.missionsCancelled,
    this.missionsFailed,
    this.missionsSuccessful,
    this.missionsTotal,
    this.tankLevel,
    this.dockTankLevel,
    this.totalCleaningHours,
    this.activity = const [],
    this.updatedAt,
  });

  final int? batteryPercent;
  final bool binFull;
  final bool charging;
  final String state;
  final String name;
  final int? batteryCycles;
  final int? avgMissionMin;
  final int? missionsCancelled;
  final int? missionsFailed;
  final int? missionsSuccessful;
  final int? missionsTotal;
  final int? tankLevel;
  final int? dockTankLevel;
  final double? totalCleaningHours;
  final List<RoombaActivity> activity;
  final DateTime? updatedAt;

  bool get hasData =>
      batteryPercent != null || state.trim().isNotEmpty || binFull || charging;

  String get stateLabel => labelForState(state);

  static String labelForState(String state) {
    switch (state.trim().toLowerCase()) {
      case 'cleaning':
        return 'Nettoyage';
      case 'paused':
        return 'En pause';
      case 'docked':
        return 'Sur base';
      case 'returning':
        return 'Retour base';
      case 'idle':
        return 'Inactif';
      case 'error':
        return 'Erreur';
      case 'unavailable':
        return 'Indisponible';
      default:
        return state.trim().isEmpty ? '—' : state;
    }
  }

  static int? _asInt(dynamic raw) {
    if (raw == null) return null;
    if (raw is num) return raw.round();
    final s = '$raw'.replaceAll('%', '').trim().toLowerCase();
    if (s.isEmpty ||
        s == 'unknown' ||
        s == 'unavailable' ||
        s == 'none' ||
        s == 'null') {
      return null;
    }
    return int.tryParse(s) ?? double.tryParse(s)?.round();
  }

  static double? _asDouble(dynamic raw) {
    if (raw == null) return null;
    if (raw is num) return raw.toDouble();
    final s = '$raw'.replaceAll('%', '').replaceAll(',', '.').trim().toLowerCase();
    if (s.isEmpty ||
        s == 'unknown' ||
        s == 'unavailable' ||
        s == 'none' ||
        s == 'null') {
      return null;
    }
    return double.tryParse(s);
  }

  static bool _asBool(dynamic raw) {
    if (raw == true) return true;
    final s = '$raw'.trim().toLowerCase();
    return s == 'true' || s == 'on' || s == '1' || s == 'yes';
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'state': state,
        'battery': batteryPercent,
        'binFull': binFull,
        'charging': charging,
        'batteryCycles': batteryCycles,
        'avgMissionMin': avgMissionMin,
        'missionsCancelled': missionsCancelled,
        'missionsFailed': missionsFailed,
        'missionsSuccessful': missionsSuccessful,
        'missionsTotal': missionsTotal,
        'tankLevel': tankLevel,
        'dockTankLevel': dockTankLevel,
        'totalCleaningHours': totalCleaningHours,
        'activity': [
          for (final a in activity)
            {
              'at': a.at?.toUtc().toIso8601String(),
              'name': a.name,
              'state': a.state,
              'label': a.label,
              'message': a.message,
            },
        ],
        'updatedAt': updatedAt?.toUtc().toIso8601String(),
      };

  factory RoombaStatus.fromJson(Map<String, dynamic> json) {
    final bat = _asInt(
      json['battery'] ?? json['batteryPercent'] ?? json['battery_level'],
    )?.clamp(0, 100);
    final activityRaw = json['activity'];
    final activity = <RoombaActivity>[];
    if (activityRaw is List) {
      for (final item in activityRaw) {
        if (item is Map) {
          activity.add(
            RoombaActivity.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }
    DateTime? updatedAt;
    final updatedRaw = json['updatedAt'] ?? json['updated_at'];
    if (updatedRaw is String && updatedRaw.trim().isNotEmpty) {
      updatedAt = DateTime.tryParse(updatedRaw.trim())?.toLocal();
    }
    updatedAt ??= DateTime.now();

    return RoombaStatus(
      batteryPercent: bat,
      binFull: _asBool(json['binFull'] ?? json['bin_full']),
      charging: _asBool(json['charging'] ?? json['en_charge']),
      state: '${json['state'] ?? json['status'] ?? ''}'.trim(),
      name: () {
        final n = '${json['name'] ?? 'Roomba'}'.trim();
        return n.isEmpty ? 'Roomba' : n;
      }(),
      batteryCycles: _asInt(json['batteryCycles'] ?? json['battery_cycles']),
      avgMissionMin: _asInt(json['avgMissionMin'] ?? json['avg_mission_min']),
      missionsCancelled:
          _asInt(json['missionsCancelled'] ?? json['missions_cancelled']),
      missionsFailed: _asInt(json['missionsFailed'] ?? json['missions_failed']),
      missionsSuccessful:
          _asInt(json['missionsSuccessful'] ?? json['missions_successful']),
      missionsTotal: _asInt(json['missionsTotal'] ?? json['missions_total']),
      tankLevel: _asInt(json['tankLevel'] ?? json['tank_level']),
      dockTankLevel: _asInt(json['dockTankLevel'] ?? json['dock_tank_level']),
      totalCleaningHours: _asDouble(
        json['totalCleaningHours'] ?? json['total_cleaning_hours'],
      ),
      activity: activity,
      updatedAt: updatedAt,
    );
  }
}

class RoombaActivity {
  const RoombaActivity({
    required this.at,
    required this.state,
    required this.label,
    this.name = 'Roomba',
    this.message = '',
  });

  final DateTime? at;
  final String state;
  final String label;
  final String name;
  final String message;

  factory RoombaActivity.fromJson(Map<String, dynamic> json) {
    final state = '${json['state'] ?? ''}'.trim();
    final labelRaw = '${json['label'] ?? ''}'.trim();
    DateTime? at;
    final atRaw = json['at'] ?? json['when'] ?? json['timestamp'];
    if (atRaw is String && atRaw.trim().isNotEmpty) {
      at = DateTime.tryParse(atRaw.trim())?.toLocal();
    } else if (atRaw is num) {
      at = DateTime.fromMillisecondsSinceEpoch(
        (atRaw > 20000000000 ? atRaw : atRaw * 1000).round(),
        isUtc: true,
      ).toLocal();
    }
    return RoombaActivity(
      at: at,
      state: state,
      label: labelRaw.isNotEmpty
          ? labelRaw
          : RoombaStatus.labelForState(state),
      name: '${json['name'] ?? 'Roomba'}'.trim().isEmpty
          ? 'Roomba'
          : '${json['name'] ?? 'Roomba'}'.trim(),
      message: '${json['message'] ?? ''}'.trim(),
    );
  }
}
