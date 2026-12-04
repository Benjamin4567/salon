import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// PBKDF2-HMAC-SHA256 password hashing.
class PasswordHasher {
  static const iterations = 120000;
  static const saltLen = 16;
  static const keyLen = 32;

  static String hash(String password, {List<int>? salt}) {
    final s = salt ?? _randomBytes(saltLen);
    final dk = _pbkdf2(utf8.encode(password), s, iterations, keyLen);
    return 'pbkdf2_sha256\$$iterations\$${base64.encode(s)}\$${base64.encode(dk)}';
  }

  static bool verify(String password, String stored) {
    final parts = stored.split('\$');
    if (parts.length != 4 || parts[0] != 'pbkdf2_sha256') return false;
    final iters = int.tryParse(parts[1]) ?? 0;
    if (iters < 10000) return false;
    final salt = base64.decode(parts[2]);
    final expect = base64.decode(parts[3]);
    final got = _pbkdf2(utf8.encode(password), salt, iters, expect.length);
    return _constEq(got, expect);
  }

  static List<int> _pbkdf2(
    List<int> password,
    List<int> salt,
    int iterations,
    int dkLen,
  ) {
    final hmac = Hmac(sha256, password);
    final blockCount = (dkLen + 31) ~/ 32;
    final out = BytesBuilder(copy: false);
    for (var block = 1; block <= blockCount; block++) {
      final blockSalt = BytesBuilder(copy: false)
        ..add(salt)
        ..add([
          (block >> 24) & 0xff,
          (block >> 16) & 0xff,
          (block >> 8) & 0xff,
          block & 0xff,
        ]);
      var u = hmac.convert(blockSalt.toBytes()).bytes;
      final t = List<int>.from(u);
      for (var i = 1; i < iterations; i++) {
        u = hmac.convert(u).bytes;
        for (var j = 0; j < t.length; j++) {
          t[j] ^= u[j];
        }
      }
      out.add(t);
    }
    return out.toBytes().sublist(0, dkLen);
  }

  static bool _constEq(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  static List<int> _randomBytes(int n) {
    final rng = Random.secure();
    return List<int>.generate(n, (_) => rng.nextInt(256));
  }
}
