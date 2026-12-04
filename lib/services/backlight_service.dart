import 'dart:io';

class BacklightService {
  File? _file;
  File? _powerFile;
  int _max = 255;
  int _current = 255;
  /// null = inconnu, 0 = allumé, 1 = éteint (bl_power).
  int? _power;

  Future<void> discover() async {
    final root = Directory('/sys/class/backlight');
    if (!await root.exists()) return;

    Directory? best;
    var bestMax = -1;

    await for (final entity in root.list()) {
      if (entity is! Directory) continue;
      final brightness = File('${entity.path}/brightness');
      final maxFile = File('${entity.path}/max_brightness');
      if (!await brightness.exists()) continue;
      var max = 255;
      if (await maxFile.exists()) {
        max = int.tryParse((await maxFile.readAsString()).trim()) ?? 255;
      }
      if (max > bestMax) {
        bestMax = max;
        best = entity;
      }
    }

    if (best == null) return;
    _file = File('${best.path}/brightness');
    _powerFile = File('${best.path}/bl_power');
    _max = bestMax < 1 ? 255 : bestMax;
    try {
      _current = int.tryParse((await _file!.readAsString()).trim()) ?? _max;
    } catch (_) {
      _current = _max;
    }
  }

  bool get available => _file != null;

  int get max => _max;

  double get ratio => _max <= 0 ? 1.0 : (_current / _max).clamp(0.0, 1.0);

  /// 0..1 → luminosité panneau (1.0 = max matériel).
  Future<void> setRatio(double ratio) async {
    final file = _file;
    if (file == null) return;
    final value = (ratio.clamp(0.05, 1.0) * _max).round().clamp(1, _max);
    // Évite les écritures sysfs inutiles (source de clignotements).
    if (_power == 0 && _current == value) return;
    try {
      final power = _powerFile;
      if (power != null && await power.exists() && _power != 0) {
        // 0 = backlight allumé
        await power.writeAsString('0');
        _power = 0;
      }
      if (_current != value) {
        await file.writeAsString('$value');
        _current = value;
      }
      _power ??= 0;
    } on FileSystemException {
      // Droits : service salon doit tourner en root.
    }
  }

  /// Pousse au maximum matériel.
  Future<void> setMax() => setRatio(1.0);

  /// Éteint complètement le panneau (bl_power = 1).
  Future<void> setOff() async {
    final power = _powerFile;
    if (power == null) return;
    if (_power == 1) return;
    try {
      if (await power.exists()) {
        await power.writeAsString('1');
        _power = 1;
      }
    } on FileSystemException {
      // Droits insuffisants.
    }
  }
}
