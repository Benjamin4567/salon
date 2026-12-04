import 'dart:io';

/// Applique un zip de bundle Flutter (même contenu que dist/salon).
class OtaUpdateService {
  OtaUpdateService._();

  static Future<Map<String, dynamic>> applyZipBytes(List<int> bytes) async {
    if (bytes.length < 1000) {
      throw StateError('Fichier trop petit (${bytes.length} o)');
    }
    // ZIP magic PK
    if (bytes[0] != 0x50 || bytes[1] != 0x4B) {
      throw StateError('Pas un fichier ZIP (attendu salon-update.zip)');
    }

    final zipPath = '/tmp/salon-update.zip';
    final dest = '/tmp/salon-bundle';
    await File(zipPath).writeAsBytes(bytes, flush: true);

    await Process.run('rm', ['-rf', dest]);
    await Process.run('mkdir', ['-p', dest]);

    var unzip = await Process.run(
      'unzip',
      ['-o', zipPath, '-d', dest],
    );
    if (unzip.exitCode != 0) {
      unzip = await Process.run('python3', [
        '-c',
        "import zipfile; zipfile.ZipFile('$zipPath').extractall('$dest')",
      ]);
      if (unzip.exitCode != 0) {
        throw StateError(
          'Décompression échouée: ${unzip.stderr}'.trim(),
        );
      }
    }

    // Compress-Archive peut créer un sous-dossier ; remonte le kernel_blob.
    if (!await File('$dest/kernel_blob.bin').exists()) {
      await for (final e in Directory(dest).list()) {
        if (e is! Directory) continue;
        final candidate = File('${e.path}/kernel_blob.bin');
        if (await candidate.exists()) {
          await Process.run('bash', [
            '-c',
            'shopt -s dotglob; mv "${e.path}"/* "$dest"/; rmdir "${e.path}" 2>/dev/null || true',
          ]);
          break;
        }
      }
    }
    if (!await File('$dest/kernel_blob.bin').exists()) {
      throw StateError('kernel_blob.bin manquant dans le zip');
    }

    final apply = File('$dest/apply.sh');
    if (!await apply.exists()) {
      throw StateError('apply.sh manquant dans le zip');
    }
    await Process.run('chmod', ['+x', apply.path]);
    await Process.run('sed', ['-i', r's/\r$//', apply.path]);

    final result = await Process.run('bash', [apply.path]);
    if (result.exitCode != 0) {
      throw StateError(
        'apply.sh exit ${result.exitCode}: ${result.stderr} ${result.stdout}'
            .trim(),
      );
    }

    String? version;
    try {
      version = (await File('/var/lib/salon/VERSION').readAsString()).trim();
    } catch (_) {}

    return {
      'ok': true,
      'message': 'Mise à jour appliquée — redémarrage app…',
      'version': version,
      'stdout': '${result.stdout}'.trim(),
    };
  }
}
