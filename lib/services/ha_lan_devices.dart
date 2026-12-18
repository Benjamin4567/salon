import 'dart:convert';
import 'dart:io';

class HaDetailRow {
  const HaDetailRow({required this.label, required this.value, this.icon});

  final String label;
  final String value;
  final String? icon;

  factory HaDetailRow.fromJson(Map<String, dynamic> json) {
    return HaDetailRow(
      label: '${json['label'] ?? ''}',
      value: '${json['value'] ?? '—'}',
      icon: '${json['icon'] ?? ''}'.trim().isEmpty
          ? null
          : '${json['icon']}'.trim(),
    );
  }
}

class HaTonerLevel {
  const HaTonerLevel({
    required this.color,
    this.label,
    this.percent,
    this.lowLevel,
  });

  final String color;
  final String? label;
  final int? percent;
  final int? lowLevel;

  factory HaTonerLevel.fromJson(Map<String, dynamic> json) {
    return HaTonerLevel(
      color: '${json['color'] ?? ''}',
      label: '${json['label'] ?? ''}'.trim().isEmpty
          ? null
          : '${json['label']}'.trim(),
      percent: (json['percent'] as num?)?.toInt(),
      lowLevel: (json['lowLevel'] as num?)?.toInt(),
    );
  }
}

class HaPrinterStatus {
  const HaPrinterStatus({
    required this.name,
    required this.state,
    required this.stateLabel,
    required this.ok,
    this.subtitle,
    this.toners = const [],
    this.details = const [],
  });

  final String name;
  final String state;
  final String stateLabel;
  final bool ok;
  final String? subtitle;
  final List<HaTonerLevel> toners;
  final List<HaDetailRow> details;

  factory HaPrinterStatus.fromJson(Map<String, dynamic> json) {
    final toners = <HaTonerLevel>[];
    final rawT = json['toners'];
    if (rawT is List) {
      for (final e in rawT) {
        if (e is Map) {
          toners.add(HaTonerLevel.fromJson(Map<String, dynamic>.from(e)));
        }
      }
    }
    final details = <HaDetailRow>[];
    final rawD = json['details'];
    if (rawD is List) {
      for (final e in rawD) {
        if (e is Map) {
          details.add(HaDetailRow.fromJson(Map<String, dynamic>.from(e)));
        }
      }
    }
    return HaPrinterStatus(
      name: '${json['name'] ?? 'Imprimante'}',
      state: '${json['state'] ?? ''}',
      stateLabel: '${json['stateLabel'] ?? json['state'] ?? ''}',
      ok: json['ok'] == true,
      subtitle: '${json['subtitle'] ?? ''}'.trim().isEmpty
          ? null
          : '${json['subtitle']}'.trim(),
      toners: toners,
      details: details,
    );
  }
}

class HaRouterStatus {
  const HaRouterStatus({
    required this.name,
    required this.ok,
    required this.wanConnected,
    this.wan = '',
    this.externalIp,
    this.downloadLabel,
    this.uploadLabel,
    this.uptimeLabel,
    this.subtitle,
    this.details = const [],
  });

  final String name;
  final bool ok;
  final bool wanConnected;
  final String wan;
  final String? externalIp;
  final String? downloadLabel;
  final String? uploadLabel;
  final String? uptimeLabel;
  final String? subtitle;
  final List<HaDetailRow> details;

  factory HaRouterStatus.fromJson(Map<String, dynamic> json) {
    final details = <HaDetailRow>[];
    final rawD = json['details'];
    if (rawD is List) {
      for (final e in rawD) {
        if (e is Map) {
          details.add(HaDetailRow.fromJson(Map<String, dynamic>.from(e)));
        }
      }
    }
    return HaRouterStatus(
      name: '${json['name'] ?? 'Routeur'}',
      ok: json['ok'] == true,
      wanConnected: json['wanConnected'] == true,
      wan: '${json['wan'] ?? ''}',
      externalIp: '${json['externalIp'] ?? ''}'.trim().isEmpty
          ? null
          : '${json['externalIp']}'.trim(),
      downloadLabel: '${json['downloadLabel'] ?? ''}'.trim().isEmpty
          ? null
          : '${json['downloadLabel']}'.trim(),
      uploadLabel: '${json['uploadLabel'] ?? ''}'.trim().isEmpty
          ? null
          : '${json['uploadLabel']}'.trim(),
      uptimeLabel: '${json['uptimeLabel'] ?? ''}'.trim().isEmpty
          ? null
          : '${json['uptimeLabel']}'.trim(),
      subtitle: '${json['subtitle'] ?? ''}'.trim().isEmpty
          ? null
          : '${json['subtitle']}'.trim(),
      details: details,
    );
  }
}

class HaLanDevicesSnapshot {
  const HaLanDevicesSnapshot({this.printer, this.router, this.error});

  final HaPrinterStatus? printer;
  final HaRouterStatus? router;
  final String? error;

  bool get hasData => printer != null || router != null;
}

/// Imprimante + routeur via `ha_lan_devices.py` (Home Assistant).
class HaLanDevicesService {
  Future<HaLanDevicesSnapshot> fetch() async {
    final script = await _scriptPath();
    if (script == null) {
      return const HaLanDevicesSnapshot(error: 'Script HA devices manquant');
    }
    try {
      final r = await Process.run(
        '/usr/bin/python3',
        [script],
      ).timeout(const Duration(seconds: 18));
      final parsed = _parseJson('${r.stdout}');
      if (parsed == null) {
        return HaLanDevicesSnapshot(
          error: '${r.stderr}'.trim().isEmpty
              ? 'Réponse HA devices invalide'
              : '${r.stderr}'.trim(),
        );
      }
      if (parsed['ok'] != true) {
        return HaLanDevicesSnapshot(
          error: '${parsed['error'] ?? 'Erreur HA devices'}',
        );
      }
      final printerRaw = parsed['printer'];
      final routerRaw = parsed['router'];
      return HaLanDevicesSnapshot(
        printer: printerRaw is Map
            ? HaPrinterStatus.fromJson(Map<String, dynamic>.from(printerRaw))
            : null,
        router: routerRaw is Map
            ? HaRouterStatus.fromJson(Map<String, dynamic>.from(routerRaw))
            : null,
      );
    } catch (e) {
      return HaLanDevicesSnapshot(error: '$e');
    }
  }

  Map<String, dynamic>? _parseJson(String out) {
    for (final line in out.trim().split('\n').reversed) {
      final t = line.trim();
      if (!t.startsWith('{')) continue;
      try {
        return jsonDecode(t) as Map<String, dynamic>;
      } catch (_) {}
    }
    return null;
  }

  Future<String?> _scriptPath() async {
    final candidates = <String>[
      '/opt/salon/ha_lan_devices.py',
      '${File(Platform.resolvedExecutable).parent.path}/ha_lan_devices.py',
      '${Directory.current.path}/ha_lan_devices.py',
      '${Directory.current.path}/pi/ha_lan_devices.py',
    ];
    for (final p in candidates) {
      if (await File(p).exists()) return p;
    }
    return null;
  }
}
