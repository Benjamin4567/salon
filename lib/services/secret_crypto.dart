import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

/// AES-256-GCM at-rest crypto + master key under `/etc/salon/master.key`.
class SecretCrypto {
  SecretCrypto._(this._key);

  final Uint8List _key;

  static const masterKeyPathLinux = '/etc/salon/master.key';

  static String masterKeyPath() {
    final fromEnv = Platform.environment['SALON_MASTER_KEY'];
    if (fromEnv != null && fromEnv.trim().isNotEmpty) {
      return fromEnv.trim();
    }
    if (Platform.isLinux) return masterKeyPathLinux;
    final home = Platform.environment['HOME'] ??
        Platform.environment['USERPROFILE'] ??
        Directory.current.path;
    return '$home/.salon/master.key';
  }

  static Future<SecretCrypto> open() async {
    final path = masterKeyPath();
    final file = File(path);
    Uint8List key;
    if (await file.exists()) {
      final raw = await file.readAsBytes();
      if (raw.length != 32) {
        throw StateError('Clé maître invalide (${raw.length} octets) : $path');
      }
      key = Uint8List.fromList(raw);
    } else {
      key = _randomBytes(32);
      await file.parent.create(recursive: true);
      await file.writeAsBytes(key, flush: true);
      try {
        await Process.run('chmod', ['600', path]);
      } catch (_) {}
    }
    return SecretCrypto._(key);
  }

  /// Envelope JSON : `{v,alg,nonce,ct}` (base64).
  String seal(String plaintext) {
    final nonce = _randomBytes(12);
    final pt = Uint8List.fromList(utf8.encode(plaintext));
    final ct = _gcm(encrypt: true, nonce: nonce, input: pt);
    return jsonEncode({
      'v': 1,
      'alg': 'AES-256-GCM',
      'nonce': base64.encode(nonce),
      'ct': base64.encode(ct),
    });
  }

  String openEnvelope(String envelopeJson) {
    final map = jsonDecode(envelopeJson) as Map<String, dynamic>;
    if (map['v'] != 1 || map['alg'] != 'AES-256-GCM') {
      throw StateError('Envelope crypto non supportée');
    }
    final nonce = base64.decode(map['nonce'] as String);
    final ct = base64.decode(map['ct'] as String);
    final pt = _gcm(
      encrypt: false,
      nonce: Uint8List.fromList(nonce),
      input: Uint8List.fromList(ct),
    );
    return utf8.decode(pt);
  }

  Uint8List _gcm({
    required bool encrypt,
    required Uint8List nonce,
    required Uint8List input,
  }) {
    final cipher = GCMBlockCipher(AESEngine())
      ..init(
        encrypt,
        AEADParameters(KeyParameter(_key), 128, nonce, Uint8List(0)),
      );
    final out = Uint8List(cipher.getOutputSize(input.length));
    var len = cipher.processBytes(input, 0, input.length, out, 0);
    len += cipher.doFinal(out, len);
    return Uint8List.sublistView(out, 0, len);
  }

  static Uint8List _randomBytes(int n) {
    final rng = Random.secure();
    return Uint8List.fromList(List<int>.generate(n, (_) => rng.nextInt(256)));
  }
}
