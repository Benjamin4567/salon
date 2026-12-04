import 'dart:convert';

import 'package:http/http.dart' as http;

/// Suivi notes OPEI (EPSIC) — données NAS via api.php.
class GradesService {
  static const defaultSiteUrl = 'https://dyndns.zonko.ch/apprentissage/';
  static const _pass = 4.0;

  /// Convertit l’URL du site en endpoint API.
  static String apiUrlFromSite(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '${defaultSiteUrl}api.php';
    final uri = Uri.tryParse(trimmed);
    if (uri == null) return '${defaultSiteUrl}api.php';
    if (uri.path.endsWith('api.php')) return uri.toString();
    final base = trimmed.endsWith('/') ? trimmed : '$trimmed/';
    return '${base}api.php';
  }

  Future<GradesSnapshot> fetch({String siteUrl = defaultSiteUrl}) async {
    final api = apiUrlFromSite(siteUrl);
    final response = await http.get(Uri.parse(api)).timeout(
      const Duration(seconds: 12),
    );
    if (response.statusCode != 200) {
      throw StateError('Notes HTTP ${response.statusCode}');
    }
    final map = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    if (map['ok'] != true) {
      throw StateError('Notes API: réponse invalide');
    }
    final data = map['data'] as Map<String, dynamic>? ?? const {};
    return GradesSnapshot.fromJson(data);
  }

  static double? _round1(double? n) {
    if (n == null || n.isNaN) return null;
    return (n * 10).round() / 10;
  }

  static double? _weightedAvg(Iterable<({double note, double coef})> items) {
    var sum = 0.0;
    var w = 0.0;
    for (final i in items) {
      if (i.coef <= 0 || i.note.isNaN) continue;
      sum += i.note * i.coef;
      w += i.coef;
    }
    if (w <= 0) return null;
    return sum / w;
  }

  static bool _isEcgCbe(String cat) => cat == 'ecg' || cat == 'cbe';

  /// Moyennes pour un filtre année / semestre (null = tous).
  static GradesStats computeStats(
    List<GradeEntry> grades, {
    int? year,
    int? semester,
  }) {
    final filtered = grades.where((g) {
      if (year != null && g.year != year) return false;
      if (semester != null && g.semester != semester) return false;
      return true;
    }).toList();

    double? byCat(String cat) => _weightedAvg(
          filtered
              .where((g) => g.category == cat)
              .map((g) => (note: g.note, coef: g.coef)),
        );

    final infoEcole = byCat('info');
    final cie = byCat('cie');
    final ecgCbe = _weightedAvg(
      filtered
          .where((g) => _isEcgCbe(g.category))
          .map((g) => (note: g.note, coef: g.coef)),
    );

    double? competencesInfo;
    if (infoEcole != null && cie != null) {
      competencesInfo = infoEcole * 0.8 + cie * 0.2;
    } else {
      competencesInfo = infoEcole ?? cie;
    }

    double? globale;
    if (competencesInfo != null && ecgCbe != null) {
      globale = competencesInfo * 0.5 + ecgCbe * 0.5;
    } else {
      globale = competencesInfo ?? ecgCbe;
    }

    return GradesStats(
      count: filtered.length,
      infoEcole: _round1(infoEcole),
      cie: _round1(cie),
      competencesInfo: _round1(competencesInfo),
      ecgCbe: _round1(ecgCbe),
      globale: _round1(globale),
    );
  }

  static GradesAnnual computeAnnual(List<GradeEntry> grades, int year) {
    final s1 = computeStats(grades, year: year, semester: 1);
    final s2 = computeStats(grades, year: year, semester: 2);

    double? annualOf(double? a, double? b) {
      if (a != null && b != null) return _round1((a + b) / 2);
      return a ?? b;
    }

    return GradesAnnual(
      s1: s1,
      s2: s2,
      competencesInfo: annualOf(s1.competencesInfo, s2.competencesInfo),
      globale: annualOf(s1.globale, s2.globale),
      ecgCbe: annualOf(s1.ecgCbe, s2.ecgCbe),
      infoEcole: annualOf(s1.infoEcole, s2.infoEcole),
      cie: annualOf(s1.cie, s2.cie),
    );
  }

  static GradesVerdict promotionVerdict(GradesAnnual annual) {
    final checks = <GradesCheck>[
      GradesCheck(
        id: 'info',
        label: 'Compétences info',
        value: annual.competencesInfo,
        pass: annual.competencesInfo == null
            ? null
            : annual.competencesInfo! >= _pass,
      ),
      GradesCheck(
        id: 'globale',
        label: 'Moyenne globale',
        value: annual.globale,
        pass: annual.globale == null ? null : annual.globale! >= _pass,
      ),
    ];

    final known = checks.where((c) => c.pass != null).toList();
    if (known.isEmpty) {
      return const GradesVerdict(
        status: GradesStatus.neutral,
        title: 'Ajoute tes premières notes',
        message: 'Dès que tu saisis des modules, on estime si tu passes l’année.',
      );
    }

    final failed = known.where((c) => c.pass == false).toList();
    final missing = checks.where((c) => c.pass == null).toList();

    if (failed.isNotEmpty) {
      return GradesVerdict(
        status: GradesStatus.bad,
        title: 'Sous la barre des 4.0',
        message: 'Il faut remonter : ${failed.map((f) => f.label).join(', ')}.',
      );
    }

    if (missing.isNotEmpty) {
      return const GradesVerdict(
        status: GradesStatus.warn,
        title: 'Bon départ',
        message: 'Pour l’instant ≥ 4.0 — continue à noter tes modules.',
      );
    }

    final weakest = known
        .map((c) => c.value!)
        .reduce((a, b) => a < b ? a : b);
    if (weakest < 4.5) {
      return const GradesVerdict(
        status: GradesStatus.warn,
        title: 'Tu passes — tout juste',
        message: 'Tu es au-dessus de 4.0. Garde une marge sur les prochains tests.',
      );
    }

    return const GradesVerdict(
      status: GradesStatus.ok,
      title: 'Tu es en train de passer',
      message: 'Ta note finale est confortablement au-dessus de 4.0.',
    );
  }

  static String formatNote(double? n) {
    if (n == null || n.isNaN) return '—';
    return _round1(n)!.toStringAsFixed(1);
  }
}

enum GradesStatus { neutral, ok, warn, bad }

class GradesCheck {
  const GradesCheck({
    required this.id,
    required this.label,
    required this.value,
    required this.pass,
  });

  final String id;
  final String label;
  final double? value;
  final bool? pass;
}

class GradesVerdict {
  const GradesVerdict({
    required this.status,
    required this.title,
    required this.message,
  });

  final GradesStatus status;
  final String title;
  final String message;
}

class GradesStats {
  const GradesStats({
    required this.count,
    this.infoEcole,
    this.cie,
    this.competencesInfo,
    this.ecgCbe,
    this.globale,
  });

  final int count;
  final double? infoEcole;
  final double? cie;
  final double? competencesInfo;
  final double? ecgCbe;
  final double? globale;
}

class GradesAnnual {
  const GradesAnnual({
    required this.s1,
    required this.s2,
    this.competencesInfo,
    this.globale,
    this.ecgCbe,
    this.infoEcole,
    this.cie,
  });

  final GradesStats s1;
  final GradesStats s2;
  final double? competencesInfo;
  final double? globale;
  final double? ecgCbe;
  final double? infoEcole;
  final double? cie;
}

class GradeEntry {
  const GradeEntry({
    required this.id,
    required this.year,
    required this.semester,
    required this.category,
    required this.subject,
    required this.note,
    required this.coef,
    this.moduleCode,
    this.date,
    this.comment = '',
  });

  final String id;
  final int year;
  final int semester;
  final String category;
  final String? moduleCode;
  final String subject;
  final double note;
  final double coef;
  final String? date;
  final String comment;

  factory GradeEntry.fromJson(Map<String, dynamic> json) {
    return GradeEntry(
      id: json['id'] as String? ?? '',
      year: (json['year'] as num?)?.toInt() ?? 1,
      semester: (json['semester'] as num?)?.toInt() ?? 1,
      category: json['category'] as String? ?? 'info',
      moduleCode: json['moduleCode'] as String?,
      subject: json['subject'] as String? ?? 'Note',
      note: (json['note'] as num?)?.toDouble() ?? 0,
      coef: (json['coef'] as num?)?.toDouble() ?? 1,
      date: json['date'] as String?,
      comment: json['comment'] as String? ?? '',
    );
  }
}

class GradesProfile {
  const GradesProfile({
    this.name = '',
    this.company = '',
    this.school = '',
    this.program = '',
    this.year = 1,
    this.semester = 1,
    this.classLabel = '',
  });

  final String name;
  final String company;
  final String school;
  final String program;
  final int year;
  final int semester;
  final String classLabel;

  factory GradesProfile.fromJson(Map<String, dynamic> json) {
    return GradesProfile(
      name: json['name'] as String? ?? '',
      company: json['company'] as String? ?? '',
      school: json['school'] as String? ?? '',
      program: json['program'] as String? ?? '',
      year: (json['year'] as num?)?.toInt() ?? 1,
      semester: (json['semester'] as num?)?.toInt() ?? 1,
      classLabel: json['classLabel'] as String? ?? '',
    );
  }

  String get metaLine {
    final parts = <String>[
      if (school.trim().isNotEmpty) school.trim(),
      if (company.trim().isNotEmpty) company.trim(),
      'A$year${classLabel.trim().isNotEmpty ? ' $classLabel' : ''} · S$semester',
    ];
    return parts.join(' · ');
  }
}

class GradesGoal {
  const GradesGoal({
    required this.id,
    required this.title,
    this.done = false,
    this.due = '',
  });

  final String id;
  final String title;
  final bool done;
  final String due;

  factory GradesGoal.fromJson(Map<String, dynamic> json) {
    return GradesGoal(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      done: json['done'] == true,
      due: json['due'] as String? ?? '',
    );
  }
}

class GradesSnapshot {
  const GradesSnapshot({
    required this.profile,
    required this.grades,
    required this.goals,
    this.savedAt,
  });

  final GradesProfile profile;
  final List<GradeEntry> grades;
  final List<GradesGoal> goals;
  final DateTime? savedAt;

  factory GradesSnapshot.fromJson(Map<String, dynamic> json) {
    final gradesJson = json['grades'] as List<dynamic>? ?? const [];
    final goalsJson = json['goals'] as List<dynamic>? ?? const [];
    DateTime? saved;
    final raw = json['savedAt'] as String?;
    if (raw != null && raw.isNotEmpty) {
      saved = DateTime.tryParse(raw);
    }
    return GradesSnapshot(
      profile: GradesProfile.fromJson(
        json['profile'] as Map<String, dynamic>? ?? const {},
      ),
      grades: gradesJson
          .whereType<Map<String, dynamic>>()
          .map(GradeEntry.fromJson)
          .toList(),
      goals: goalsJson
          .whereType<Map<String, dynamic>>()
          .map(GradesGoal.fromJson)
          .toList(),
      savedAt: saved,
    );
  }

  GradesAnnual get annual =>
      GradesService.computeAnnual(grades, profile.year);

  GradesVerdict get verdict => GradesService.promotionVerdict(annual);

  List<GradeEntry> get recentGrades {
    final sorted = [...grades];
    sorted.sort((a, b) {
      final da = a.date ?? '';
      final db = b.date ?? '';
      return db.compareTo(da);
    });
    return sorted;
  }
}
