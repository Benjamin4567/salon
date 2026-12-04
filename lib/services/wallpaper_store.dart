import 'dart:io';

import 'config_store.dart';

/// Fonds d’écran uploadés — persistants hors du bundle app.
class WallpaperStore {
  WallpaperStore._();

  static const allowedExt = {'.jpg', '.jpeg', '.png', '.webp'};

  static Directory dir() {
    final parent = ConfigStore.encryptedFile().parent;
    return Directory('${parent.path}${Platform.pathSeparator}wallpapers');
  }

  static Future<Directory> ensureDir() async {
    final d = dir();
    if (!await d.exists()) {
      await d.create(recursive: true);
    }
    return d;
  }

  /// Id sûr = nom de fichier uniquement (pas de path traversal).
  static String? sanitizeId(String? raw) {
    final id = (raw ?? '').trim().replaceAll(RegExp(r'[\\/]+'), '');
    if (id.isEmpty || id == '.' || id == '..') return null;
    if (id.contains('..')) return null;
    final lower = id.toLowerCase();
    final ok = allowedExt.any((e) => lower.endsWith(e));
    if (!ok) return null;
    return id;
  }

  static File? fileForId(String? raw) {
    final id = sanitizeId(raw);
    if (id == null) return null;
    return File('${dir().path}${Platform.pathSeparator}$id');
  }

  /// Chemin résolu si le wallpaper sélectionné existe encore.
  static File? resolveSelected(String wallpaperId) {
    final f = fileForId(wallpaperId);
    if (f == null) return null;
    if (!f.existsSync()) return null;
    return f;
  }

  static Future<List<File>> listFiles() async {
    final d = await ensureDir();
    final out = <File>[];
    await for (final e in d.list(followLinks: false)) {
      if (e is! File) continue;
      final id = sanitizeId(e.uri.pathSegments.isEmpty
          ? e.path.split(Platform.pathSeparator).last
          : e.uri.pathSegments.last);
      if (id == null) continue;
      out.add(e);
    }
    out.sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
    return out;
  }

  static String newId(String originalName) {
    final base = originalName.split(RegExp(r'[\\/]')).last;
    var ext = '';
    final dot = base.lastIndexOf('.');
    if (dot >= 0) {
      ext = base.substring(dot).toLowerCase();
    }
    if (!allowedExt.contains(ext)) ext = '.jpg';
    final now = DateTime.now();
    final stamp =
        '${now.year.toString().padLeft(4, '0')}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}-'
        '${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}${now.second.toString().padLeft(2, '0')}';
    var slug = base.substring(0, dot >= 0 ? dot : base.length).toLowerCase();
    slug = slug.replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'-+'), '-');
    slug = slug.replaceAll(RegExp(r'^-|-$'), '');
    if (slug.isEmpty) slug = 'fond';
    if (slug.length > 40) slug = slug.substring(0, 40);
    return '$stamp-$slug$ext';
  }
}
