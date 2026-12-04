import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

/// Cache disque des logos d’équipes (téléchargés une fois depuis l’URL API).
class TeamLogoCache {
  TeamLogoCache._();

  static const assetDir = 'assets/logos';
  static const cacheDirs = [
    '/var/lib/salon/logos',
    '/opt/salon/logos',
    'logos',
  ];

  static final Map<String, ImageProvider> _memory = {};
  static final Map<String, Future<ImageProvider?>> _inflight = {};

  static String slug(String name) {
    var s = name.trim().toLowerCase();
    const map = {
      'ä': 'a',
      'ö': 'o',
      'ü': 'u',
      'à': 'a',
      'â': 'a',
      'é': 'e',
      'è': 'e',
      'ê': 'e',
      'ë': 'e',
      'î': 'i',
      'ï': 'i',
      'ô': 'o',
      'ù': 'u',
      'û': 'u',
      'ç': 'c',
      'ñ': 'n',
      'ß': 'ss',
    };
    for (final e in map.entries) {
      s = s.replaceAll(e.key, e.value);
    }
    s = s.replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'-+'), '-');
    return s.replaceAll(RegExp(r'^-|-$'), '');
  }

  /// Résout un logo : mémoire → cache disque → asset bundlé → téléchargement.
  static Future<ImageProvider?> resolve({
    required String teamName,
    String? remoteUrl,
  }) {
    final key = slug(teamName);
    if (key.isEmpty) return Future.value(null);
    final cached = _memory[key];
    if (cached != null) return Future.value(cached);
    return _inflight.putIfAbsent(
      key,
      () => _resolveOnce(key, remoteUrl).whenComplete(() => _inflight.remove(key)),
    );
  }

  /// Précharge sans bloquer l’UI (appelé après fetch des matchs).
  static void prefetch(String teamName, String? remoteUrl) {
    // ignore: discarded_futures
    resolve(teamName: teamName, remoteUrl: remoteUrl);
  }

  static Future<ImageProvider?> _resolveOnce(String key, String? remoteUrl) async {
    if (!kIsWeb) {
      for (final dir in cacheDirs) {
        final file = File('$dir/$key.png');
        if (await file.exists()) {
          final bytes = await file.readAsBytes();
          if (bytes.length > 200) {
            final provider = MemoryImage(Uint8List.fromList(bytes));
            _memory[key] = provider;
            return provider;
          }
        }
      }
    }

    final assetPath = '$assetDir/$key.png';
    try {
      final data = await rootBundle.load(assetPath);
      final bytes = data.buffer.asUint8List();
      if (bytes.length > 200) {
        final provider = MemoryImage(bytes);
        _memory[key] = provider;
        if (!kIsWeb) {
          // ignore: discarded_futures
          _persist(key, bytes);
        }
        return provider;
      }
    } catch (_) {}

    final url = (remoteUrl ?? '').trim();
    if (url.isEmpty || kIsWeb) return null;
    try {
      final response = await http
          .get(
            Uri.parse(url),
            headers: const {
              'User-Agent': 'SalonKiosk/1.0 (+local; team logos)',
              'Accept': 'image/*,*/*',
            },
          )
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200 || response.bodyBytes.length < 200) {
        return null;
      }
      final bytes = response.bodyBytes;
      await _persist(key, bytes);
      final provider = MemoryImage(bytes);
      _memory[key] = provider;
      return provider;
    } catch (_) {
      return null;
    }
  }

  static Future<void> _persist(String key, List<int> bytes) async {
    for (final dirPath in cacheDirs) {
      try {
        final dir = Directory(dirPath);
        if (!await dir.exists()) {
          await dir.create(recursive: true);
        }
        final file = File('${dir.path}/$key.png');
        await file.writeAsBytes(bytes, flush: true);
        return;
      } catch (_) {
        // Essaie le dossier suivant (ex. /var/lib non accessible).
      }
    }
  }
}
