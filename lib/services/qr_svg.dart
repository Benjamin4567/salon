import 'dart:convert';

import 'package:qr/qr.dart';

/// QR code en SVG (data-URI) — sans CDN externe.
String qrDataUri(String payload, {int size = 200}) {
  final code = QrCode.fromData(
    data: payload,
    errorCorrectLevel: QrErrorCorrectLevel.M,
  );
  final image = QrImage(code);
  final n = image.moduleCount;
  final buf = StringBuffer();
  buf.write(
    '<svg xmlns="http://www.w3.org/2000/svg" width="$size" height="$size" '
    'viewBox="0 0 $n $n" shape-rendering="crispEdges">',
  );
  buf.write('<rect width="$n" height="$n" fill="#ffffff"/>');
  for (var y = 0; y < n; y++) {
    for (var x = 0; x < n; x++) {
      if (image.isDark(y, x)) {
        buf.write('<rect x="$x" y="$y" width="1" height="1" fill="#000000"/>');
      }
    }
  }
  buf.write('</svg>');
  final b64 = base64.encode(utf8.encode(buf.toString()));
  return 'data:image/svg+xml;base64,$b64';
}
