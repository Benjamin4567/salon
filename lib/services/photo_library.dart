import 'dart:io';

import 'package:flutter/foundation.dart';

/// Photos locales pour le fond / cadre Frameo.
class PhotoLibrary {
  PhotoLibrary._();

  static const primaryDir = '/var/lib/salon/photos';
  static const dirs = [
    primaryDir,
    '/opt/salon/photos',
    'photos',
  ];

  static const extensions = {'.jpg', '.jpeg', '.png', '.webp'};

  static bool isImagePath(String path) {
    final n = path.toLowerCase();
    return extensions.any(n.endsWith);
  }

  /// Toutes les images, triées (dirs dans l’ordre, premier non vide gagne).
  static Future<List<File>> listImages() async {
    if (kIsWeb) return const [];
    for (final dirPath in dirs) {
      try {
        final dir = Directory(dirPath);
        if (!await dir.exists()) continue;
        final files = await dir
            .list()
            .where((e) => e is File)
            .cast<File>()
            .where((f) => isImagePath(f.path))
            .toList();
        if (files.isEmpty) continue;
        files.sort((a, b) => a.path.compareTo(b.path));
        return files;
      } catch (_) {}
    }
    return const [];
  }

  /// Une photo du jour (stable pour le dashboard).
  static Future<File?> pickForDay([DateTime? day]) async {
    final files = await listImages();
    if (files.isEmpty) return null;
    final d = day ?? DateTime.now();
    return files[d.day % files.length];
  }
}
