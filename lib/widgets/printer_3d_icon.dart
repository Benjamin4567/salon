import 'package:flutter/material.dart';

/// Icône silhouette d’imprimante 3D cartésienne (cadre + tête + plateau).
class Printer3dIcon extends StatelessWidget {
  const Printer3dIcon({
    super.key,
    required this.color,
    this.size = 26,
  });

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _Printer3dPainter(color),
      ),
    );
  }
}

class _Printer3dPainter extends CustomPainter {
  const _Printer3dPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.08
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    Offset p(double x, double y) => Offset(x * s, y * s);

    // Cadre ouvert type Prusa / CoreXY.
    final frame = Path()
      ..moveTo(p(0.18, 0.86).dx, p(0.18, 0.86).dy)
      ..lineTo(p(0.18, 0.16).dx, p(0.18, 0.16).dy)
      ..lineTo(p(0.82, 0.16).dx, p(0.82, 0.16).dy)
      ..lineTo(p(0.82, 0.86).dx, p(0.82, 0.86).dy);
    canvas.drawPath(frame, stroke);

    // Pieds.
    canvas.drawLine(p(0.10, 0.90), p(0.28, 0.90), stroke);
    canvas.drawLine(p(0.72, 0.90), p(0.90, 0.90), stroke);

    // Portique horizontal.
    canvas.drawLine(p(0.22, 0.36), p(0.78, 0.36), stroke);

    // Tête d’extrusion.
    final head = RRect.fromRectAndRadius(
      Rect.fromCenter(center: p(0.50, 0.46), width: s * 0.22, height: s * 0.16),
      Radius.circular(s * 0.03),
    );
    canvas.drawRRect(head, stroke);
    canvas.drawLine(p(0.50, 0.54), p(0.50, 0.62), stroke);
    final nozzle = Path()
      ..moveTo(p(0.44, 0.62).dx, p(0.44, 0.62).dy)
      ..lineTo(p(0.56, 0.62).dx, p(0.56, 0.62).dy)
      ..lineTo(p(0.50, 0.70).dx, p(0.50, 0.70).dy)
      ..close();
    canvas.drawPath(nozzle, fill);

    // Plateau chauffant + pièce en cours.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(s * 0.28, s * 0.76, s * 0.44, s * 0.08),
        Radius.circular(s * 0.02),
      ),
      fill,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(s * 0.42, s * 0.68, s * 0.16, s * 0.08),
        Radius.circular(s * 0.015),
      ),
      stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _Printer3dPainter oldDelegate) =>
      oldDelegate.color != color;
}
