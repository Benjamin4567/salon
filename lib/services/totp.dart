import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// RFC 6238 TOTP (SHA-1, 30s, 6 digits) + Base32 helpers.
class Totp {
  static const periodSec = 30;
  static const digits = 6;

  static String generateSecret({int bytes = 20}) {
    final rng = Random.secure();
    final raw = List<int>.generate(bytes, (_) => rng.nextInt(256));
    return base32Encode(raw);
  }

  static String otpauthUri({
    required String secret,
    required String account,
    String issuer = 'Salon',
  }) {
    final label = Uri.encodeComponent('$issuer:$account');
    final q = {
      'secret': secret,
      'issuer': issuer,
      'algorithm': 'SHA1',
      'digits': '$digits',
      'period': '$periodSec',
    };
    final qs = q.entries
        .map((e) => '${e.key}=${Uri.encodeQueryComponent(e.value)}')
        .join('&');
    return 'otpauth://totp/$label?$qs';
  }

  static String code(String base32Secret, {DateTime? now}) {
    final key = base32Decode(base32Secret);
    final ts = (now ?? DateTime.now().toUtc()).millisecondsSinceEpoch ~/ 1000;
    final counter = ts ~/ periodSec;
    return _hotp(key, counter);
  }

  static bool verify(
    String base32Secret,
    String userCode, {
    DateTime? now,
    int window = 1,
  }) {
    final cleaned = userCode.replaceAll(RegExp(r'\s'), '');
    if (!RegExp(r'^\d{6}$').hasMatch(cleaned)) return false;
    final ts = (now ?? DateTime.now().toUtc()).millisecondsSinceEpoch ~/ 1000;
    final counter = ts ~/ periodSec;
    for (var w = -window; w <= window; w++) {
      if (_hotp(base32Decode(base32Secret), counter + w) == cleaned) {
        return true;
      }
    }
    return false;
  }

  static String _hotp(List<int> key, int counter) {
    final data = ByteData(8)..setUint64(0, counter);
    final mac = Hmac(sha1, key).convert(data.buffer.asUint8List()).bytes;
    final offset = mac[mac.length - 1] & 0x0f;
    final bin = ((mac[offset] & 0x7f) << 24) |
        ((mac[offset + 1] & 0xff) << 16) |
        ((mac[offset + 2] & 0xff) << 8) |
        (mac[offset + 3] & 0xff);
    final otp = bin % 1000000;
    return otp.toString().padLeft(digits, '0');
  }

  static const _b32 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';

  static String base32Encode(List<int> bytes) {
    final out = StringBuffer();
    var buffer = 0;
    var bitsLeft = 0;
    for (final b in bytes) {
      buffer = (buffer << 8) | b;
      bitsLeft += 8;
      while (bitsLeft >= 5) {
        out.write(_b32[(buffer >> (bitsLeft - 5)) & 31]);
        bitsLeft -= 5;
      }
    }
    if (bitsLeft > 0) {
      out.write(_b32[(buffer << (5 - bitsLeft)) & 31]);
    }
    return out.toString();
  }

  static List<int> base32Decode(String input) {
    final cleaned = input.toUpperCase().replaceAll(RegExp(r'[^A-Z2-7]'), '');
    var buffer = 0;
    var bitsLeft = 0;
    final out = <int>[];
    for (final ch in cleaned.codeUnits) {
      final val = _b32.indexOf(String.fromCharCode(ch));
      if (val < 0) continue;
      buffer = (buffer << 5) | val;
      bitsLeft += 5;
      if (bitsLeft >= 8) {
        out.add((buffer >> (bitsLeft - 8)) & 0xff);
        bitsLeft -= 8;
      }
    }
    return out;
  }
}
