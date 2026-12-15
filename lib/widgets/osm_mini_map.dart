import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

/// Petite carte OpenStreetMap (tuiles) avec 1–2 marqueurs — sans service staticmap.
class OsmMiniMap extends StatelessWidget {
  const OsmMiniMap({
    super.key,
    required this.latA,
    required this.lonA,
    this.latB,
    this.lonB,
    this.labelA = 'Départ',
    this.labelB = 'Arrivée',
    this.borderRadius = 16,
  });

  final double latA;
  final double lonA;
  final double? latB;
  final double? lonB;
  final String labelA;
  final String labelB;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        if (w <= 0 || h <= 0) return const SizedBox.shrink();
        final plan = _MapPlan.compute(
          width: w,
          height: h,
          latA: latA,
          lonA: lonA,
          latB: latB,
          lonB: lonB,
        );
        return ClipRRect(
          borderRadius: BorderRadius.circular(borderRadius),
          child: Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: Color(0xFF1A2330)),
              for (final t in plan.tiles)
                Positioned(
                  left: t.left,
                  top: t.top,
                  width: plan.tilePx,
                  height: plan.tilePx,
                  child: Image.network(
                    t.url,
                    fit: BoxFit.cover,
                    headers: const {
                      'User-Agent': 'SalonKiosk/1.0 (family mural; bercher-ch)',
                    },
                    errorBuilder: (_, __, ___) => const ColoredBox(
                      color: Color(0xFF243044),
                    ),
                    loadingBuilder: (context, child, progress) {
                      if (progress == null) return child;
                      return const ColoredBox(color: Color(0xFF1E2A3C));
                    },
                  ),
                ),
              // Ligne départ → arrivée
              if (plan.pointB != null)
                CustomPaint(
                  painter: _RoutePainter(
                    a: plan.pointA,
                    b: plan.pointB!,
                  ),
                ),
              _Marker(
                offset: plan.pointA,
                color: SalonTheme.accent,
                icon: Icons.home_rounded,
              ),
              if (plan.pointB != null)
                _Marker(
                  offset: plan.pointB!,
                  color: const Color(0xFFFF8FAB),
                  icon: Icons.place_rounded,
                ),
              Positioned(
                left: 10,
                bottom: 10,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    latB == null ? labelA : '$labelA → $labelB',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Marker extends StatelessWidget {
  const _Marker({
    required this.offset,
    required this.color,
    required this.icon,
  });

  final Offset offset;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: offset.dx - 14,
      top: offset.dy - 28,
      child: Icon(icon, color: color, size: 28, shadows: const [
        Shadow(color: Colors.black54, blurRadius: 6),
      ]),
    );
  }
}

class _RoutePainter extends CustomPainter {
  _RoutePainter({required this.a, required this.b});

  final Offset a;
  final Offset b;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = SalonTheme.accent.withValues(alpha: 0.75)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(a, b, paint);
  }

  @override
  bool shouldRepaint(covariant _RoutePainter old) =>
      old.a != a || old.b != b;
}

class _Tile {
  const _Tile({
    required this.url,
    required this.left,
    required this.top,
  });
  final String url;
  final double left;
  final double top;
}

class _MapPlan {
  const _MapPlan({
    required this.tiles,
    required this.tilePx,
    required this.pointA,
    required this.pointB,
  });

  final List<_Tile> tiles;
  final double tilePx;
  final Offset pointA;
  final Offset? pointB;

  static _MapPlan compute({
    required double width,
    required double height,
    required double latA,
    required double lonA,
    double? latB,
    double? lonB,
  }) {
    final destLat = latB;
    final destLon = lonB;
    final hasB = destLat != null && destLon != null;
    final midLat = hasB ? (latA + destLat) / 2 : latA;
    final midLon = hasB ? (lonA + destLon) / 2 : lonA;

    var zoom = 15;
    if (hasB) {
      final meters = _haversine(latA, lonA, destLat, destLon);
      if (meters < 250) {
        zoom = 16;
      } else if (meters < 1200) {
        zoom = 15;
      } else if (meters < 5000) {
        zoom = 14;
      } else if (meters < 20000) {
        zoom = 12;
      } else {
        zoom = 10;
      }
    }

    const tileSize = 256.0;
    final worldPx = _latLonToPixel(midLat, midLon, zoom);
    final originX = worldPx.dx - width / 2;
    final originY = worldPx.dy - height / 2;

    final startTx = (originX / tileSize).floor();
    final startTy = (originY / tileSize).floor();
    final endTx = ((originX + width) / tileSize).ceil();
    final endTy = ((originY + height) / tileSize).ceil();
    final n = 1 << zoom;

    final tiles = <_Tile>[];
    for (var ty = startTy; ty <= endTy; ty++) {
      for (var tx = startTx; tx <= endTx; tx++) {
        final wrappedX = ((tx % n) + n) % n;
        if (ty < 0 || ty >= n) continue;
        tiles.add(
          _Tile(
            url: 'https://tile.openstreetmap.org/$zoom/$wrappedX/$ty.png',
            left: tx * tileSize - originX,
            top: ty * tileSize - originY,
          ),
        );
      }
    }

    Offset toScreen(double lat, double lon) {
      final p = _latLonToPixel(lat, lon, zoom);
      return Offset(p.dx - originX, p.dy - originY);
    }

    return _MapPlan(
      tiles: tiles,
      tilePx: tileSize,
      pointA: toScreen(latA, lonA),
      pointB: hasB ? toScreen(destLat, destLon) : null,
    );
  }

  static Offset _latLonToPixel(double lat, double lon, int zoom) {
    final n = math.pow(2.0, zoom) * 256.0;
    final x = (lon + 180.0) / 360.0 * n;
    final latRad = lat * math.pi / 180.0;
    final y = (1 -
            math.log(math.tan(latRad) + 1 / math.cos(latRad)) / math.pi) /
        2 *
        n;
    return Offset(x, y);
  }

  static double _haversine(double lat1, double lon1, double lat2, double lon2) {
    const r = 6371000.0;
    final p1 = lat1 * math.pi / 180;
    final p2 = lat2 * math.pi / 180;
    final dLat = (lat2 - lat1) * math.pi / 180;
    final dLon = (lon2 - lon1) * math.pi / 180;
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(p1) * math.cos(p2) * math.sin(dLon / 2) * math.sin(dLon / 2);
    return 2 * r * math.asin(math.sqrt(a));
  }
}
