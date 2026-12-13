import 'dart:convert';
import 'dart:io';

/// Cases cochées du planning Nala — une semaine ISO à la fois.
class NalaFeedStore {
  static const path = '/var/lib/salon/nala_feed.json';
  static const birthDate = '2026-06-03';

  static File _file() {
    try {
      final f = File(path);
      return f;
    } catch (_) {
      return File('nala_feed.json');
    }
  }

  /// Clé semaine = date du lundi (`2026-12-08`).
  static String weekKey([DateTime? now]) {
    final n = now ?? DateTime.now();
    final monday = DateTime(n.year, n.month, n.day)
        .subtract(Duration(days: n.weekday - DateTime.monday));
    final y = monday.year.toString().padLeft(4, '0');
    final m = monday.month.toString().padLeft(2, '0');
    final d = monday.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static Future<Set<String>> loadChecks([DateTime? now]) async {
    try {
      final file = _file();
      if (!await file.exists()) return {};
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return {};
      final map = jsonDecode(raw);
      if (map is! Map) return {};
      final week = map['week']?.toString() ?? '';
      if (week != weekKey(now)) return {};
      final checks = map['checks'];
      if (checks is! List) return {};
      return {
        for (final c in checks)
          if (c != null && '$c'.trim().isNotEmpty) '$c'.trim(),
      };
    } catch (_) {
      return {};
    }
  }

  static Future<void> saveChecks(Set<String> checks, [DateTime? now]) async {
    try {
      final file = _file();
      await file.parent.create(recursive: true);
      final payload = {
        'week': weekKey(now),
        'checks': checks.toList()..sort(),
        'updatedAt': DateTime.now().toUtc().toIso8601String(),
      };
      await file.writeAsString(
        '${const JsonEncoder.withIndent('  ').convert(payload)}\n',
      );
    } catch (_) {
      // Lecteur / permissions : ignore.
    }
  }

  static String checkKey(String taskId, int weekdayMon0) =>
      '$taskId|$weekdayMon0';

  /// Âge depuis [birthDate] (ex. « 6 mois et 10 jours »).
  static String ageLabel([DateTime? now]) {
    final birth = DateTime.tryParse(birthDate);
    if (birth == null) return '—';
    final n = now ?? DateTime.now();
    if (n.isBefore(birth)) return 'pas encore née';
    var years = n.year - birth.year;
    var months = n.month - birth.month;
    var days = n.day - birth.day;
    if (days < 0) {
      final prevMonth = DateTime(n.year, n.month, 0);
      days += prevMonth.day;
      months -= 1;
    }
    if (months < 0) {
      months += 12;
      years -= 1;
    }
    final parts = <String>[];
    if (years > 0) {
      parts.add(years == 1 ? '1 an' : '$years ans');
    }
    if (months > 0) {
      parts.add(months == 1 ? '1 mois' : '$months mois');
    }
    if (days > 0 || parts.isEmpty) {
      parts.add(days <= 1 ? '$days jour' : '$days jours');
    }
    if (parts.length == 1) return parts.first;
    if (parts.length == 2) return '${parts[0]} et ${parts[1]}';
    return '${parts[0]}, ${parts[1]} et ${parts[2]}';
  }

  static String birthLabelFr() {
    const months = [
      '',
      'janvier',
      'février',
      'mars',
      'avril',
      'mai',
      'juin',
      'juillet',
      'août',
      'septembre',
      'octobre',
      'novembre',
      'décembre',
    ];
    final d = DateTime.tryParse(birthDate);
    if (d == null) return birthDate;
    return '${d.day} ${months[d.month]} ${d.year}';
  }
}
