import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Version de l’app (fichier VERSION du bundle ou asset).
class AppVersion {
  AppVersion._();

  static const assetPath = 'assets/version.txt';
  static const diskPaths = [
    '/opt/salon/VERSION',
    '/var/lib/salon/VERSION',
    'VERSION',
  ];

  static String? _cached;
  static String? _builtAt;

  static String get label => _cached ?? 'dev';
  static String? get builtAt => _builtAt;

  static Future<String> load() async {
    if (_cached != null) return _cached!;

    if (!kIsWeb) {
      for (final path in diskPaths) {
        try {
          final file = File(path);
          if (await file.exists()) {
            final text = (await file.readAsString()).trim();
            if (text.isNotEmpty) {
              _parse(text);
              return _cached!;
            }
          }
        } catch (_) {}
      }
    }

    try {
      final text = (await rootBundle.loadString(assetPath)).trim();
      if (text.isNotEmpty) {
        _parse(text);
        return _cached!;
      }
    } catch (_) {}

    _cached = '0.1.0+dev';
    return _cached!;
  }

  static void _parse(String raw) {
    final lines = raw
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    if (lines.isEmpty) {
      _cached = 'unknown';
      return;
    }
    _cached = lines.first;
    for (final line in lines.skip(1)) {
      if (line.startsWith('built=')) {
        _builtAt = line.substring(6).trim();
      }
    }
  }
}
