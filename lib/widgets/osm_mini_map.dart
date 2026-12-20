import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/travel_service.dart';
import '../theme.dart';

/// Carte OpenStreetMap interactive : tuiles, itinéraire réel, pan / zoom.
class OsmMiniMap extends StatefulWidget {
  const OsmMiniMap({
    super.key,
    required this.latA,
    required this.lonA,
    this.latB,
    this.lonB,
    this.route = const [],
    this.labelA = 'Départ',
    this.labelB = 'Arrivée',
    this.borderRadius = 16,
  });

  final double latA;
  final double lonA;
  final double? latB;
  final double? lonB;
  final List<GeoPoint> route;
  final String labelA;
  final String labelB;
  final double borderRadius;

  @override
  State<OsmMiniMap> createState() => _OsmMiniMapState();
}

class _OsmMiniMapState extends State<OsmMiniMap> {
  double? _centerLat;
  double? _centerLon;
  int? _zoom;
  Size? _fittedFor;
  Offset _scaleOrigin = Offset.zero;
  int _scaleStartZoom = 13;

  List<GeoPoint> get _route {
    if (widget.route.length >= 2) return widget.route;
    final latB = widget.latB;
    final lonB = widget.lonB;
    if (latB == null || lonB == null) {
      return [GeoPoint(lat: widget.latA, lon: widget.lonA, label: '')];
    }
    return [
      GeoPoint(lat: widget.latA, lon: widget.lonA, label: ''),
      GeoPoint(lat: latB, lon: lonB, label: ''),
    ];
  }

  void _fit(Size size) {
    final pts = _route;
    var minLat = pts.first.lat;
    var maxLat = pts.first.lat;
    var minLon = pts.first.lon;
    var maxLon = pts.first.lon;
    for (final p in pts) {
      minLat = math.min(minLat, p.lat);
      maxLat = math.max(maxLat, p.lat);
      minLon = math.min(minLon, p.lon);
      maxLon = math.max(maxLon, p.lon);
    }
    _centerLat = (minLat + maxLat) / 2;
    _centerLon = (minLon + maxLon) / 2;
    _zoom = _MapPlan.fitZoom(
      minLat: minLat,
      maxLat: maxLat,
      minLon: minLon,
      maxLon: maxLon,
      width: size.width,
      height: size.height,
    );
    _fittedFor = size;
  }

  void _ensureFit(Size size) {
    if (_centerLat == null ||
        _zoom == null ||
        _fittedFor == null ||
        (_fittedFor!.width - size.width).abs() > 2 ||
        (_fittedFor!.height - size.height).abs() > 2) {
      _fit(size);
    }
  }

  void _pan(Offset delta) {
    final zoom = _zoom ?? 13;
    final world = _MapPlan.latLonToPixel(_centerLat!, _centerLon!, zoom);
    final next = _MapPlan.pixelToLatLon(world - delta, zoom);
    setState(() {
      _centerLat = next.dx;
      _centerLon = next.dy;
    });
  }

  void _setZoom(int zoom) {
    setState(() => _zoom = zoom.clamp(6, 17));
  }

  @override
  void didUpdateWidget(covariant OsmMiniMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.latA != widget.latA ||
        oldWidget.lonA != widget.lonA ||
        oldWidget.latB != widget.latB ||
        oldWidget.lonB != widget.lonB ||
        oldWidget.route.length != widget.route.length) {
      _centerLat = null;
      _zoom = null;
      _fittedFor = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        if (w <= 0 || h <= 0) return const SizedBox.shrink();
        final size = Size(w, h);
        _ensureFit(size);
        final plan = _MapPlan.compute(
          width: w,
          height: h,
          centerLat: _centerLat!,
          centerLon: _centerLon!,
          zoom: _zoom!,
          latA: widget.latA,
          lonA: widget.lonA,
          latB: widget.latB,
          lonB: widget.lonB,
          route: widget.route,
        );
        return ClipRRect(
          borderRadius: BorderRadius.circular(widget.borderRadius),
          child: Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: Color(0xFF1A2330)),
              GestureDetector(
                onScaleStart: (d) {
                  _scaleOrigin = d.focalPoint;
                  _scaleStartZoom = _zoom ?? 13;
                },
                onScaleUpdate: (d) {
                  if (d.pointerCount >= 2) {
                    final next = (_scaleStartZoom + math.log(d.scale) / math.ln2)
                        .round();
                    if (next != _zoom) _setZoom(next);
                    return;
                  }
                  final delta = d.focalPoint - _scaleOrigin;
                  _scaleOrigin = d.focalPoint;
                  _pan(delta);
                },
                child: Stack(
                  fit: StackFit.expand,
                  children: [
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
                            'User-Agent':
                                'SalonKiosk/1.0 (family mural; bercher-ch)',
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
                    CustomPaint(
                      painter: _RoutePainter(points: plan.routeScreen),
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
                  ],
                ),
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
                    widget.latB == null
                        ? widget.labelA
                        : '${widget.labelA} → ${widget.labelB}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 8,
                top: 8,
                child: Column(
                  children: [
                    _ZoomBtn(
                      icon: Icons.add,
                      onTap: () => _setZoom((_zoom ?? 13) + 1),
                    ),
                    const SizedBox(height: 6),
                    _ZoomBtn(
                      icon: Icons.remove,
                      onTap: () => _setZoom((_zoom ?? 13) - 1),
                    ),
                    const SizedBox(height: 6),
                    _ZoomBtn(
                      icon: Icons.zoom_out_map_rounded,
                      onTap: () => setState(() => _fit(size)),
                    ),
                  ],
                ),
              ),
              const Positioned(
                right: 8,
                bottom: 8,
                child: Text(
                  '© OpenStreetMap',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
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

class _ZoomBtn extends StatelessWidget {
  const _ZoomBtn({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          width: 34,
          height: 34,
          child: Icon(icon, color: Colors.white, size: 18),
        ),
      ),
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
  _RoutePainter({required this.points});

  final List<Offset> points;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    final outline = Paint()
      ..color = Colors.black.withValues(alpha: 0.45)
      ..strokeWidth = 6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final paint = Paint()
      ..color = SalonTheme.accent.withValues(alpha: 0.92)
      ..strokeWidth = 3.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, outline);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _RoutePainter old) => old.points != points;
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
    required this.routeScreen,
  });

  final List<_Tile> tiles;
  final double tilePx;
  final Offset pointA;
  final Offset? pointB;
  final List<Offset> routeScreen;

  static _MapPlan compute({
    required double width,
    required double height,
    required double centerLat,
    required double centerLon,
    required int zoom,
    required double latA,
    required double lonA,
    double? latB,
    double? lonB,
    List<GeoPoint> route = const [],
  }) {
    const tileSize = 256.0;
    final worldPx = latLonToPixel(centerLat, centerLon, zoom);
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
      final p = latLonToPixel(lat, lon, zoom);
      return Offset(p.dx - originX, p.dy - originY);
    }

    final hasB = latB != null && lonB != null;
    final routePts = route.length >= 2
        ? route
        : [
            GeoPoint(lat: latA, lon: lonA, label: ''),
            if (hasB) GeoPoint(lat: latB, lon: lonB, label: ''),
          ];

    return _MapPlan(
      tiles: tiles,
      tilePx: tileSize,
      pointA: toScreen(latA, lonA),
      pointB: hasB ? toScreen(latB, lonB) : null,
      routeScreen: [
        for (final p in routePts) toScreen(p.lat, p.lon),
      ],
    );
  }

  static int fitZoom({
    required double minLat,
    required double maxLat,
    required double minLon,
    required double maxLon,
    required double width,
    required double height,
  }) {
    for (var zoom = 16; zoom >= 6; zoom--) {
      final a = latLonToPixel(maxLat, minLon, zoom);
      final b = latLonToPixel(minLat, maxLon, zoom);
      final dx = (b.dx - a.dx).abs();
      final dy = (b.dy - a.dy).abs();
      if (dx <= width - 48 && dy <= height - 48) return zoom;
    }
    return 6;
  }

  static Offset latLonToPixel(double lat, double lon, int zoom) {
    final n = math.pow(2.0, zoom) * 256.0;
    final x = (lon + 180.0) / 360.0 * n;
    final latRad = lat * math.pi / 180.0;
    final y = (1 -
            math.log(math.tan(latRad) + 1 / math.cos(latRad)) / math.pi) /
        2 *
        n;
    return Offset(x, y);
  }

  static Offset pixelToLatLon(Offset pixel, int zoom) {
    final n = math.pow(2.0, zoom) * 256.0;
    final lon = pixel.dx / n * 360.0 - 180.0;
    final latRad = math.atan(_sinh(math.pi * (1 - 2 * pixel.dy / n)));
    return Offset(latRad * 180.0 / math.pi, lon);
  }

  static double _sinh(double x) => (math.exp(x) - math.exp(-x)) / 2;
}
