import 'dart:io';
import 'dart:typed_data';

import 'photo_library.dart';

class PhotoMeta {
  const PhotoMeta({
    required this.id,
    required this.name,
    required this.size,
    required this.modifiedAt,
  });

  final String id;
  final String name;
  final int size;
  final DateTime modifiedAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'size': size,
        'modifiedAt': modifiedAt.toUtc().toIso8601String(),
        'url': '/api/photos/$id',
      };
}

/// CRUD fichiers sous `/var/lib/salon/photos`.
class PhotoLibraryStore {
  PhotoLibraryStore._();

  static Directory dir() => Directory(PhotoLibrary.primaryDir);

  static Future<void> ensureDir() async {
    final d = dir();
    if (!await d.exists()) {
      await d.create(recursive: true);
    }
  }

  static String _safeName(String raw) {
    var name = raw.trim().replaceAll(RegExp(r'[\\/]+'), '');
    name = name.replaceAll(RegExp(r'[^\w.\- ]+'), '_');
    if (name.isEmpty) name = 'photo_${DateTime.now().millisecondsSinceEpoch}.jpg';
    if (!PhotoLibrary.isImagePath(name)) {
      name = '$name.jpg';
    }
    return name;
  }

  static String idFor(File f) => Uri.encodeComponent(f.uri.pathSegments.last);

  static File? fileForId(String id) {
    final name = Uri.decodeComponent(id);
    if (name.contains('/') || name.contains('\\') || name.contains('..')) {
      return null;
    }
    if (!PhotoLibrary.isImagePath(name)) return null;
    return File('${PhotoLibrary.primaryDir}${Platform.pathSeparator}$name');
  }

  static Future<List<PhotoMeta>> list() async {
    await ensureDir();
    final files = <File>[];
    await for (final e in dir().list()) {
      if (e is File && PhotoLibrary.isImagePath(e.path)) files.add(e);
    }
    files.sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
    return [
      for (final f in files)
        PhotoMeta(
          id: idFor(f),
          name: f.uri.pathSegments.last,
          size: f.lengthSync(),
          modifiedAt: f.lastModifiedSync(),
        ),
    ];
  }

  static Future<PhotoMeta> saveBytes(Uint8List bytes, String filename) async {
    await ensureDir();
    var name = _safeName(filename);
    var target = File('${PhotoLibrary.primaryDir}${Platform.pathSeparator}$name');
    if (await target.exists()) {
      final stem = name.contains('.')
          ? name.substring(0, name.lastIndexOf('.'))
          : name;
      final ext = name.contains('.')
          ? name.substring(name.lastIndexOf('.'))
          : '.jpg';
      name = '${stem}_${DateTime.now().millisecondsSinceEpoch}$ext';
      target = File('${PhotoLibrary.primaryDir}${Platform.pathSeparator}$name');
    }
    await target.writeAsBytes(bytes, flush: true);
    return PhotoMeta(
      id: idFor(target),
      name: name,
      size: bytes.length,
      modifiedAt: target.lastModifiedSync(),
    );
  }

  static Future<bool> delete(String id) async {
    final f = fileForId(id);
    if (f == null || !await f.exists()) return false;
    await f.delete();
    return true;
  }
}
