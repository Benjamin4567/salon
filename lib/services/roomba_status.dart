/// État Roomba poussé par Home Assistant → bandeau accueil.
class RoombaStatus {
  const RoombaStatus({
    this.batteryPercent,
    this.binFull = false,
    this.state = '',
    this.name = 'Roomba',
    this.updatedAt,
  });

  final int? batteryPercent;
  final bool binFull;
  final String state;
  final String name;
  final DateTime? updatedAt;

  bool get hasData =>
      batteryPercent != null || state.trim().isNotEmpty || binFull;

  String get stateLabel {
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
      default:
        return state.trim().isEmpty ? '—' : state;
    }
  }

  factory RoombaStatus.fromJson(Map<String, dynamic> json) {
    final batRaw = json['battery'] ?? json['batteryPercent'] ?? json['battery_level'];
    int? bat;
    if (batRaw is num) {
      bat = batRaw.round().clamp(0, 100);
    } else if (batRaw != null) {
      bat = int.tryParse('$batRaw'.replaceAll('%', '').trim())?.clamp(0, 100);
    }
    final bin = json['binFull'] == true ||
        json['bin_full'] == true ||
        '${json['binFull'] ?? json['bin_full'] ?? ''}'.toLowerCase() == 'true' ||
        '${json['binFull'] ?? ''}'.toLowerCase() == 'on';
    return RoombaStatus(
      batteryPercent: bat,
      binFull: bin,
      state: '${json['state'] ?? json['status'] ?? ''}'.trim(),
      name: '${json['name'] ?? 'Roomba'}'.trim().isEmpty
          ? 'Roomba'
          : '${json['name'] ?? 'Roomba'}'.trim(),
      updatedAt: DateTime.now(),
    );
  }

  RoombaStatus copyWith({
    int? batteryPercent,
    bool? binFull,
    String? state,
    String? name,
    DateTime? updatedAt,
  }) {
    return RoombaStatus(
      batteryPercent: batteryPercent ?? this.batteryPercent,
      binFull: binFull ?? this.binFull,
      state: state ?? this.state,
      name: name ?? this.name,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
