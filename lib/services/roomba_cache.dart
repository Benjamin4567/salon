import 'dart:convert';
import 'dart:io';

import 'roomba_status.dart';

/// Dernier statut Roomba persisté (évite le trou au démarrage).
class RoombaCache {
  static const path = '/var/lib/salon/roomba_status.json';

  static Future<RoombaStatus?> load() async {
    try {
      final file = File(path);
      if (!await file.exists()) return null;
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return null;
      final map = jsonDecode(raw);
      if (map is! Map) return null;
      return RoombaStatus.fromJson(Map<String, dynamic>.from(map));
    } catch (_) {
      return null;
    }
  }

  static Future<void> save(RoombaStatus status) async {
    try {
      final file = File(path);
      await file.parent.create(recursive: true);
      await file.writeAsString(
        '${const JsonEncoder.withIndent('  ').convert(status.toJson())}\n',
      );
    } catch (_) {
      // Lecteur / permissions : ignore.
    }
  }
}
