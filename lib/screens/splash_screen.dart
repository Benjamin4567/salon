import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/chrome.dart';
import '../widgets/photo_backdrop.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, this.status, this.showSnow = true});

  /// Étape en cours (réseau, mises à jour, météo…).
  final String? status;
  final bool showSnow;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _enter;
  late final AnimationController _breathe;
  late final Animation<double> _fade;
  late final Animation<double> _rise;
  late final Animation<double> _markScale;

  @override
  void initState() {
    super.initState();
    _enter = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..forward();
    _breathe = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat(reverse: true);

    _fade = CurvedAnimation(parent: _enter, curve: Curves.easeOutCubic);
    _rise = Tween<double>(begin: 18, end: 0).animate(
      CurvedAnimation(parent: _enter, curve: Curves.easeOutCubic),
    );
    _markScale = Tween<double>(begin: 0.86, end: 1).animate(
      CurvedAnimation(parent: _enter, curve: Curves.easeOutBack),
    );
  }

  @override
  void dispose() {
    _enter.dispose();
    _breathe.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final label = (widget.status == null || widget.status!.trim().isEmpty)
        ? 'Un instant…'
        : widget.status!.trim();

    return Scaffold(
      backgroundColor: SalonTheme.bg,
      body: PhotoBackdrop(
        snow: widget.showSnow,
        child: Atmosphere(
          child: AnimatedBuilder(
            animation: Listenable.merge([_enter, _breathe]),
            builder: (context, _) {
              final glow = 0.22 + (_breathe.value * 0.14);
              return Stack(
                fit: StackFit.expand,
                children: [
                  // Halo sable animé derrière la marque
                  Align(
                    alignment: const Alignment(0, -0.12),
                    child: Container(
                      width: 280,
                      height: 280,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            SalonTheme.sand.withValues(alpha: glow),
                            SalonTheme.amberGlow.withValues(alpha: glow * 0.25),
                            Colors.transparent,
                          ],
                          stops: const [0.0, 0.35, 1.0],
                        ),
                      ),
                    ),
                  ),
                  Center(
                    child: Opacity(
                      opacity: _fade.value,
                      child: Transform.translate(
                        offset: Offset(0, _rise.value),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Transform.scale(
                              scale: _markScale.value,
                              child: const SalonMark(size: 108),
                            ),
                            const SizedBox(height: 28),
                            Text(
                              'SALON',
                              style: TextStyle(
                                fontFamily: SalonTheme.displayFont,
                                fontFamilyFallback: SalonTheme.fontFallbacks,
                                color: SalonTheme.sand.withValues(alpha: 0.92),
                                letterSpacing: 6.5,
                                fontSize: 26,
                                fontWeight: FontWeight.w300,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Benjamin',
                              style: TextStyle(
                                fontFamily: SalonTheme.uiFont,
                                fontFamilyFallback: SalonTheme.fontFallbacks,
                                color: SalonTheme.muted.withValues(alpha: 0.9),
                                letterSpacing: 1.4,
                                fontSize: 15,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                            const SizedBox(height: 40),
                            SizedBox(
                              width: 160,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(99),
                                child: LinearProgressIndicator(
                                  minHeight: 2.5,
                                  backgroundColor: Colors.white.withValues(
                                    alpha: 0.08,
                                  ),
                                  color: SalonTheme.sand.withValues(
                                    alpha: 0.55 + (_breathe.value * 0.25),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 18),
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 320),
                              transitionBuilder: (child, anim) => FadeTransition(
                                opacity: anim,
                                child: SlideTransition(
                                  position: Tween<Offset>(
                                    begin: const Offset(0, 0.15),
                                    end: Offset.zero,
                                  ).animate(anim),
                                  child: child,
                                ),
                              ),
                              child: Text(
                                label,
                                key: ValueKey(label),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: SalonTheme.uiFont,
                                  fontFamilyFallback: SalonTheme.fontFallbacks,
                                  color: SalonTheme.muted.withValues(
                                    alpha: 0.85,
                                  ),
                                  fontSize: 14,
                                  letterSpacing: 0.5,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // Lueur basse type coucher de soleil
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 160,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Color.lerp(
                                const Color(0x00C47A3A),
                                const Color(0x55C47A3A),
                                0.35 + 0.2 * math.sin(_breathe.value * math.pi),
                              )!,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
