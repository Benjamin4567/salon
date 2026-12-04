import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import '../models.dart';
import 'secret_crypto.dart';

class ConfigStore {
  static const assetPath = 'assets/config/default.json';

  static SecretCrypto? _crypto;

  static Future<SecretCrypto> crypto() async {
    return _crypto ??= await SecretCrypto.open();
  }

  static File plainFile() {
    final fromEnv = Platform.environment['SALON_CONFIG'];
    if (fromEnv != null && fromEnv.isNotEmpty) {
      final p = fromEnv.trim();
      if (p.endsWith('.enc')) {
        return File(p.substring(0, p.length - 4) + '.json');
      }
      return File(p);
    }
    final home = Platform.environment['HOME'];
    if (home != null && home.isNotEmpty) {
      return File('$home/config.json');
    }
    return File('${Directory.current.path}/config.json');
  }

  static File encryptedFile() {
    final plain = plainFile();
    final path = plain.path;
    if (path.endsWith('.json')) {
      return File('${path.substring(0, path.length - 5)}.enc');
    }
    return File('$path.enc');
  }

  /// Ancien chemin (compat).
  static File runtimeFile() => plainFile();

  static Future<AppConfig> load() async {
    final crypto = await ConfigStore.crypto();
    final enc = encryptedFile();
    final plain = plainFile();

    if (await enc.exists()) {
      final opened = crypto.openEnvelope(await enc.readAsString());
      return AppConfig.fromJson(jsonDecode(opened) as Map<String, dynamic>);
    }

    if (await plain.exists()) {
      final raw = await plain.readAsString();
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final cfg = AppConfig.fromJson(json);
      await save(cfg);
      try {
        await plain.delete();
      } catch (_) {}
      return cfg;
    }

    final raw = await rootBundle.loadString(assetPath);
    final cfg = AppConfig.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    await save(cfg);
    return cfg;
  }

  static Future<void> save(AppConfig config) async {
    final crypto = await ConfigStore.crypto();
    final enc = encryptedFile();
    await enc.parent.create(recursive: true);
    const encoder = JsonEncoder.withIndent('  ');
    final sealed = crypto.seal(encoder.convert(config.toJson()));
    await enc.writeAsString('$sealed\n', flush: true);
    try {
      await Process.run('chmod', ['600', enc.path]);
    } catch (_) {}
    final plain = plainFile();
    if (await plain.exists()) {
      try {
        await plain.delete();
      } catch (_) {}
    }
  }
}
