import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../theme.dart';

/// Aperçu plein écran « quelqu’un sonne » (flux live plus tard via caméra).
class DoorbellOverlay extends StatefulWidget {
  const DoorbellOverlay({
    super.key,
    required this.onClose,
    this.preview = true,
    this.autoCloseAfter = const Duration(seconds: 45),
  });

  final VoidCallback onClose;
  final bool preview;
  final Duration autoCloseAfter;

  @override
  State<DoorbellOverlay> createState() => _DoorbellOverlayState();
}

class _DoorbellOverlayState extends State<DoorbellOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;
  Timer? _autoClose;
  Timer? _clock;
  late DateTime _now;

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _now = DateTime.now());
    });
    if (widget.autoCloseAfter > Duration.zero) {
      _autoClose = Timer(widget.autoCloseAfter, widget.onClose);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    _autoClose?.cancel();
    _clock?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.72),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  AnimatedBuilder(
                    animation: _pulse,
                    builder: (context, _) {
                      final a = 0.55 + (_pulse.value * 0.45);
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xE0C62828),
                          borderRadius: BorderRadius.circular(8),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFFC62828)
                                  .withValues(alpha: a * 0.45),
                              blurRadius: 12,
                            ),
                          ],
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.circle, size: 8, color: Colors.white),
                            SizedBox(width: 6),
                            Text(
                              'LIVE',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Porte d’entrée',
                          style: TextStyle(
                            fontFamily: SalonTheme.uiFont,
                            fontFamilyFallback: SalonTheme.fontFallbacks,
                            color: SalonTheme.text,
                            fontWeight: FontWeight.w600,
                            fontSize: 20,
                          ),
                        ),
                        Text(
                          widget.preview
                              ? 'Aperçu — flux caméra dès la Reolink'
                              : 'Visiteur à la porte',
                          style: TextStyle(
                            fontFamily: SalonTheme.uiFont,
                            fontFamilyFallback: SalonTheme.fontFallbacks,
                            color: SalonTheme.sandDim,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${_now.hour.toString().padLeft(2, '0')}:'
                    '${_now.minute.toString().padLeft(2, '0')}:'
                    '${_now.second.toString().padLeft(2, '0')}',
                    style: TextStyle(
                      fontFamily: SalonTheme.uiFont,
                      color: SalonTheme.sandDim,
                      fontSize: 14,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 10),
                  IconButton(
                    onPressed: widget.onClose,
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.white.withValues(alpha: 0.08),
                    ),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      const _FakeLiveFeed(),
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 16,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(
                                16,
                                14,
                                16,
                                14,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xCC10151E),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.12),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: SalonTheme.sand
                                          .withValues(alpha: 0.18),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      Icons.doorbell_rounded,
                                      color: SalonTheme.sand,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          'Quelqu’un sonne',
                                          style: TextStyle(
                                            fontFamily: SalonTheme.uiFont,
                                            fontFamilyFallback:
                                                SalonTheme.fontFallbacks,
                                            color: SalonTheme.text,
                                            fontWeight: FontWeight.w600,
                                            fontSize: 16,
                                          ),
                                        ),
                                        Text(
                                          widget.preview
                                              ? 'Simulation depuis le portail'
                                              : 'Carillon intérieur + notif',
                                          style: TextStyle(
                                            fontFamily: SalonTheme.uiFont,
                                            color: SalonTheme.sandDim,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  FilledButton(
                                    onPressed: widget.onClose,
                                    style: FilledButton.styleFrom(
                                      backgroundColor: SalonTheme.sand,
                                      foregroundColor: const Color(0xFF1A1208),
                                    ),
                                    child: const Text('Fermer'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Faux flux caméra (animation) — remplacé par WebRTC/HLS plus tard.
class _FakeLiveFeed extends StatefulWidget {
  const _FakeLiveFeed();

  @override
  State<_FakeLiveFeed> createState() => _FakeLiveFeedState();
}

class _FakeLiveFeedState extends State<_FakeLiveFeed>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion;

  @override
  void initState() {
    super.initState();
    _motion = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat();
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _motion,
      builder: (context, _) {
        final t = _motion.value;
        return CustomPaint(
          painter: _DoorCamPainter(t),
          child: const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.videocam_rounded,
                  size: 56,
                  color: Color(0x66FFFFFF),
                ),
                SizedBox(height: 10),
                Text(
                  'Flux en direct',
                  style: TextStyle(
                    color: Color(0xAAFFFFFF),
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'La vraie caméra s’affichera ici',
                  style: TextStyle(
                    color: Color(0x77FFFFFF),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _DoorCamPainter extends CustomPainter {
  _DoorCamPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final shift = math.sin(t * math.pi * 2) * 0.04;
    final g = Paint()
      ..shader = LinearGradient(
        begin: Alignment(-0.2 + shift, -1),
        end: Alignment(0.3 - shift, 1),
        colors: const [
          Color(0xFF1A2330),
          Color(0xFF2A3545),
          Color(0xFF121820),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, g);

    // Silhouette porte
    final doorW = size.width * 0.28;
    final doorH = size.height * 0.62;
    final doorRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(size.width * 0.5, size.height * 0.48),
        width: doorW,
        height: doorH,
      ),
      const Radius.circular(8),
    );
    canvas.drawRRect(
      doorRect,
      Paint()..color = const Color(0x44201810),
    );
    canvas.drawRRect(
      doorRect,
      Paint()
        ..color = const Color(0x55FFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // Scanline légère (effet caméra)
    final y = (t * size.height * 1.2) % (size.height + 40) - 20;
    canvas.drawRect(
      Rect.fromLTWH(0, y, size.width, 28),
      Paint()..color = const Color(0x14FFFFFF),
    );
  }

  @override
  bool shouldRepaint(covariant _DoorCamPainter oldDelegate) =>
      oldDelegate.t != t;
}
