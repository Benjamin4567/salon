import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme.dart';

/// Teinte légère selon l’ambiance — laisse voir le fond photo.
class Atmosphere extends StatelessWidget {
  const Atmosphere({
    super.key,
    required this.child,
    this.mood = AtmosphereMood.day,
  });

  final Widget child;
  final AtmosphereMood mood;

  @override
  Widget build(BuildContext context) {
    final wash = switch (mood) {
      AtmosphereMood.night => const Color(0x55202840),
      AtmosphereMood.party => const Color(0x44301810),
      AtmosphereMood.day => const Color(0x2218100C),
    };

    return AnimatedContainer(
      duration: const Duration(milliseconds: 800),
      curve: Curves.easeInOutCubic,
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0, -0.2),
                radius: 1.2,
                colors: [wash, Colors.transparent],
              ),
            ),
          ),
          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment.center,
                  radius: 1.15,
                  colors: [
                    Color(0x00000000),
                    Color(0x48000000),
                  ],
                  stops: [0.55, 1.0],
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

enum AtmosphereMood { day, night, party }

/// Carte verre bleu-nuit (comme les maquettes).
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.filled = true,
    this.glow = false,
    this.clipContent = true,
    this.onTap,
  });

  final Widget child;
  final EdgeInsets padding;
  final bool filled;
  final bool glow;

  /// false = laisse les glyphes/ombres dépasser (évite coupe horloge).
  final bool clipContent;

  /// Ouvre la page liée (accueil → détail).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = SalonTheme.radiusLg;
    late final Widget card;
    if (!filled) {
      card = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(color: SalonTheme.glassBorder),
        ),
        child: Padding(padding: padding, child: child),
      );
    } else {
      final decoration = BoxDecoration(
        borderRadius: radius,
        color: SalonTheme.glass,
        border: Border.all(color: SalonTheme.glassBorder),
        boxShadow: SalonTheme.softLift,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.10),
            Colors.white.withValues(alpha: 0.03),
            Colors.black.withValues(alpha: 0.22),
          ],
        ),
      );

      final body = Stack(
        clipBehavior: Clip.none,
        children: [
          if (glow)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(-0.5, -0.7),
                      radius: 1.15,
                      colors: [
                        SalonTheme.accent.withValues(alpha: 0.10),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          Padding(padding: padding, child: child),
        ],
      );

      // clipContent:false → pas de ClipRRect ni BackdropFilter :
      // le blur crée un saveLayer qui coupe les glyphes (bande sur HH:mm).
      if (!clipContent) {
        card = DecoratedBox(decoration: decoration, child: body);
      } else {
        card = ClipRRect(
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
            child: DecoratedBox(decoration: decoration, child: body),
          ),
        );
      }
    }

    if (onTap == null) return card;
    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: card,
      ),
    );
  }
}

class SalonMark extends StatelessWidget {
  const SalonMark({super.key, this.size = 72, this.dim = false});

  final double size;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _MarkPainter(dim: dim),
    );
  }
}

/// Marque + mot « SALON » — signal de marque fort.
class SalonBrand extends StatelessWidget {
  const SalonBrand({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SalonMark(size: compact ? 22 : 26, dim: true),
        SizedBox(width: compact ? 8 : 10),
        Text(
          'SALON',
          style: TextStyle(
            fontFamily: SalonTheme.displayFont,
            fontFamilyFallback: SalonTheme.fontFallbacks,
            fontSize: compact ? 13 : 15,
            fontWeight: FontWeight.w400,
            letterSpacing: compact ? 3.2 : 3.8,
            color: SalonTheme.sand.withValues(alpha: 0.72),
            height: 1,
          ),
        ),
      ],
    );
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter({required this.dim});

  final bool dim;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = dim
          ? SalonTheme.sand.withValues(alpha: 0.5)
          : SalonTheme.sand
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.055
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final inset = size.width * 0.12;
    final rect = RRect.fromRectAndRadius(
      Rect.fromLTWH(inset, inset, size.width - inset * 2, size.height - inset * 2),
      Radius.circular(size.width * 0.18),
    );
    canvas.drawRRect(rect, stroke);

    final lineY = size.height * 0.62;
    canvas.drawLine(
      Offset(size.width * 0.28, lineY),
      Offset(size.width * 0.72, lineY),
      stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _MarkPainter oldDelegate) =>
      oldDelegate.dim != dim;
}

/// Label section style hotel (caps + tracking).
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontFamily: SalonTheme.uiFont,
        fontFamilyFallback: SalonTheme.fontFallbacks,
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 2.6,
        color: SalonTheme.sandDim,
      ),
    );
  }
}

/// Séparateur vertical fin champagne.
class Hairline extends StatelessWidget {
  const Hairline({super.key, this.height = 28, this.horizontal = false});

  final double height;
  final bool horizontal;

  @override
  Widget build(BuildContext context) {
    if (horizontal) {
      return Container(
        height: 1,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Colors.transparent,
              SalonTheme.sand.withValues(alpha: 0.22),
              Colors.transparent,
            ],
          ),
        ),
      );
    }
    return Container(
      width: 1,
      height: height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.transparent,
            SalonTheme.sand.withValues(alpha: 0.28),
            Colors.transparent,
          ],
        ),
      ),
    );
  }
}
