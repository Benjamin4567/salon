import 'dart:convert';
import 'dart:io';

class Ha3dPrinterEntity {
  const Ha3dPrinterEntity({
    required this.id,
    required this.domain,
    required this.name,
    required this.state,
    required this.display,
    this.unit = '',
    this.disabled = false,
  });

  final String id;
  final String domain;
  final String name;
  final String state;
  final String display;
  final String unit;
  final bool disabled;

  factory Ha3dPrinterEntity.fromJson(Map<String, dynamic> json) {
    return Ha3dPrinterEntity(
      id: '${json['id'] ?? ''}',
      domain: '${json['domain'] ?? ''}',
      name: '${json['name'] ?? ''}',
      state: '${json['state'] ?? ''}',
      display: '${json['display'] ?? '—'}',
      unit: '${json['unit'] ?? ''}',
      disabled: json['disabled'] == true,
    );
  }
}

class Ha3dPrinterButton {
  const Ha3dPrinterButton({
    required this.id,
    required this.name,
    required this.available,
  });

  final String id;
  final String name;
  final bool available;

  factory Ha3dPrinterButton.fromJson(Map<String, dynamic> json) {
    return Ha3dPrinterButton(
      id: '${json['id'] ?? ''}',
      name: '${json['name'] ?? ''}',
      available: json['available'] == true,
    );
  }
}

class Ha3dPrinterSnapshot {
  const Ha3dPrinterSnapshot({
    this.ok = false,
    this.name = 'Prusa MK4',
    this.state = '',
    this.stateLabel = '—',
    this.printerOk = false,
    this.printing = false,
    this.progress,
    this.filename = '—',
    this.material = '—',
    this.started = '—',
    this.finished = '—',
    this.speed = '—',
    this.flow = '—',
    this.nozzle = '—',
    this.nozzleTarget = '—',
    this.bed = '—',
    this.bedTarget = '—',
    this.fanHotend = '—',
    this.fanPrint = '—',
    this.x = '—',
    this.y = '—',
    this.z = '—',
    this.nozzleDiameter = '—',
    this.minExtrusion = '—',
    this.mmu = '—',
    this.previewPath,
    this.previewOk = false,
    this.buttons = const [],
    this.entities = const [],
    this.error,
  });

  final bool ok;
  final String name;
  final String state;
  final String stateLabel;
  final bool printerOk;
  final bool printing;
  final double? progress;
  final String filename;
  final String material;
  final String started;
  final String finished;
  final String speed;
  final String flow;
  final String nozzle;
  final String nozzleTarget;
  final String bed;
  final String bedTarget;
  final String fanHotend;
  final String fanPrint;
  final String x;
  final String y;
  final String z;
  final String nozzleDiameter;
  final String minExtrusion;
  final String mmu;
  final String? previewPath;
  final bool previewOk;
  final List<Ha3dPrinterButton> buttons;
  final List<Ha3dPrinterEntity> entities;
  final String? error;

  bool get hasData => ok && error == null;

  factory Ha3dPrinterSnapshot.fromJson(Map<String, dynamic> json) {
    final entities = <Ha3dPrinterEntity>[];
    final rawE = json['entities'];
    if (rawE is List) {
      for (final e in rawE) {
        if (e is Map) {
          entities.add(Ha3dPrinterEntity.fromJson(Map<String, dynamic>.from(e)));
        }
      }
    }
    final buttons = <Ha3dPrinterButton>[];
    final rawB = json['buttons'];
    if (rawB is List) {
      for (final e in rawB) {
        if (e is Map) {
          buttons.add(Ha3dPrinterButton.fromJson(Map<String, dynamic>.from(e)));
        }
      }
    }
    return Ha3dPrinterSnapshot(
      ok: json['ok'] == true,
      name: '${json['name'] ?? 'Prusa MK4'}',
      state: '${json['state'] ?? ''}',
      stateLabel: '${json['stateLabel'] ?? '—'}',
      printerOk: json['printerOk'] == true,
      printing: json['printing'] == true,
      progress: (json['progress'] as num?)?.toDouble(),
      filename: '${json['filename'] ?? '—'}',
      material: '${json['material'] ?? '—'}',
      started: '${json['started'] ?? '—'}',
      finished: '${json['finished'] ?? '—'}',
      speed: '${json['speed'] ?? '—'}',
      flow: '${json['flow'] ?? '—'}',
      nozzle: '${json['nozzle'] ?? '—'}',
      nozzleTarget: '${json['nozzleTarget'] ?? '—'}',
      bed: '${json['bed'] ?? '—'}',
      bedTarget: '${json['bedTarget'] ?? '—'}',
      fanHotend: '${json['fanHotend'] ?? '—'}',
      fanPrint: '${json['fanPrint'] ?? '—'}',
      x: '${json['x'] ?? '—'}',
      y: '${json['y'] ?? '—'}',
      z: '${json['z'] ?? '—'}',
      nozzleDiameter: '${json['nozzleDiameter'] ?? '—'}',
      minExtrusion: '${json['minExtrusion'] ?? '—'}',
      mmu: '${json['mmu'] ?? '—'}',
      previewPath: '${json['previewPath'] ?? ''}'.trim().isEmpty
          ? null
          : '${json['previewPath']}'.trim(),
      previewOk: json['previewOk'] == true,
      buttons: buttons,
      entities: entities,
      error: json['ok'] == true ? null : '${json['error'] ?? 'Erreur imprimante'}',
    );
  }
}

/// Prusa MK4 via `ha_3d_printer.py` (Home Assistant / PrusaLink).
class Ha3dPrinterService {
  Future<Ha3dPrinterSnapshot> fetch() => _run(const []);

  Future<Ha3dPrinterSnapshot> press(String entityId) =>
      _run(['press', entityId]);

  Future<Ha3dPrinterSnapshot> _run(List<String> args) async {
    final script = await _scriptPath();
    if (script == null) {
      return const Ha3dPrinterSnapshot(
        error: 'Script imprimante 3D manquant',
      );
    }
    try {
      final r = await Process.run(
        '/usr/bin/python3',
        [script, ...args],
      ).timeout(const Duration(seconds: 22));
      final parsed = _parseJson('${r.stdout}');
      if (parsed == null) {
        return Ha3dPrinterSnapshot(
          error: '${r.stderr}'.trim().isEmpty
              ? 'Réponse imprimante invalide'
              : '${r.stderr}'.trim(),
        );
      }
      return Ha3dPrinterSnapshot.fromJson(parsed);
    } catch (e) {
      return Ha3dPrinterSnapshot(error: '$e');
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
      '/opt/salon/ha_3d_printer.py',
      '${File(Platform.resolvedExecutable).parent.path}/ha_3d_printer.py',
      '${Directory.current.path}/ha_3d_printer.py',
      '${Directory.current.path}/pi/ha_3d_printer.py',
    ];
    for (final p in candidates) {
      if (await File(p).exists()) return p;
    }
    return null;
  }
}
