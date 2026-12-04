import 'dart:convert';
import 'dart:io';

/// APK de l’app chevet (Galaxy S8) hébergé sur le Pi pour OTA.
class ChevetApkStore {
  ChevetApkStore._();

  static const dirPath = '/var/lib/salon/chevet';
  static const apkName = 'salon-chevet.apk';
  static const metaName = 'version.json';

  static Directory get dir => Directory(dirPath);
  static File get apkFile => File('$dirPath/$apkName');
  static File get metaFile => File('$dirPath/$metaName');

  static Future<Map<String, dynamic>> infoJson() async {
    try {
      if (await metaFile.exists()) {
        final map = jsonDecode(await metaFile.readAsString());
        if (map is Map<String, dynamic>) {
          final size = await apkFile.exists() ? await apkFile.length() : 0;
          return {
            'available': size > 0,
            'versionCode': (map['versionCode'] as num?)?.toInt() ?? 0,
            'versionName': map['versionName']?.toString() ?? '',
            'sizeBytes': size,
          };
        }
      }
    } catch (_) {}
    final size = await apkFile.exists() ? await apkFile.length() : 0;
    return {
      'available': size > 0,
      'versionCode': 0,
      'versionName': '',
      'sizeBytes': size,
    };
  }

  static Future<void> saveApk(
    List<int> bytes, {
    required int versionCode,
    required String versionName,
  }) async {
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    await apkFile.writeAsBytes(bytes, flush: true);
    await metaFile.writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'versionCode': versionCode,
        'versionName': versionName,
        'uploadedAt': DateTime.now().toUtc().toIso8601String(),
      }),
    );
  }
}
