import 'dart:io';

import 'package:flutter/material.dart';

/// Accès à la photo affichée (carte vibes / aperçu).
class PhotoScope extends InheritedWidget {
  const PhotoScope({
    super.key,
    required this.photo,
    required this.assetFallback,
    required super.child,
  });

  final File? photo;
  final String assetFallback;

  static PhotoScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<PhotoScope>();
  }

  static File? of(BuildContext context) {
    return maybeOf(context)?.photo;
  }

  @override
  bool updateShouldNotify(PhotoScope oldWidget) =>
      photo != oldWidget.photo || assetFallback != oldWidget.assetFallback;
}

/// Fond tableau de bord : wallpaper coucher de soleil (maquette).
/// Les photos de la bibliothèque restent pour le mode Frameo, pas ici.
class PhotoBackdrop extends StatelessWidget {
  const PhotoBackdrop({super.key, required this.child});

  final Widget child;

  static const bundledWallpaper = 'assets/wallpapers/sunset.jpg';

  @override
  Widget build(BuildContext context) {
    return PhotoScope(
      photo: null,
      assetFallback: bundledWallpaper,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            bundledWallpaper,
            fit: BoxFit.cover,
            alignment: Alignment.center,
            errorBuilder: (_, __, ___) => const ColoredBox(
              color: Color(0xFF1A120E),
            ),
          ),
          // Voile léger pour lisibilité des cartes verre
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.38),
                  Colors.black.withValues(alpha: 0.22),
                  Colors.black.withValues(alpha: 0.50),
                ],
                stops: const [0.0, 0.45, 1.0],
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}
