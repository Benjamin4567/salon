import 'dart:convert';
import 'dart:io';

class HaTonerLevel {
  const HaTonerLevel({required this.color, this.percent});

  final String color;
  final int? percent;
}

class HaPrinterStatus {
  const HaPrinterStatus({
    required this.name,
    required this.state,
    required this.stateLabel,
    required this.ok,
    this.toners = const [],
  });

  final String name;
  final String state;
  final String stateLabel;
  final bool ok;
  final List<HaTonerLevel> toners;

  factory HaPrinterStatus.fromJson(Map<String, dynamic> json) {
    final raw = json['toners'];
    final toners = <HaTonerLevel>[];
    if (raw is List) {
      for (final e in raw) {
        if (e is! Map) continue;
        final m = Map<String, dynamic>.from(e);
        toners.add(
          HaTonerLevel(
            color: '${m['color'] ?? ''}',
            percent: (m['percent'] as num?)?.toInt(),
          ),
        );
      }
    }
    return HaPrinterStatus(
      name: '${json['name'] ?? 'Imprimante'}',
      state: '${json['state'] ?? ''}',
      stateLabel: '${json['stateLabel'] ?? json['state'] ?? ''}',
      ok: json['ok'] == true,
      toners: toners,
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
  });

  final String name;
  final bool ok;
  final bool wanConnected;
  final String wan;
  final String? externalIp;
  final String? downloadLabel;
  final String? uploadLabel;
  final String? uptimeLabel;

  factory HaRouterStatus.fromJson(Map<String, dynamic> json) {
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
