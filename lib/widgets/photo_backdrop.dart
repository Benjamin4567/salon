import 'dart:io';

import 'package:flutter/material.dart';

import '../services/wallpaper_store.dart';
import 'snowfall.dart';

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

/// Fond plein écran : fill (pas de bandes) + cover net par-dessus.
class AdaptiveWallpaper extends StatelessWidget {
  const AdaptiveWallpaper({
    super.key,
    required this.wallpaperId,
    this.dimmed = false,
  });

  final String wallpaperId;
  final bool dimmed;

  static const bundledWallpaper = 'assets/wallpapers/sunset.jpg';

  static File? resolveFile(String wallpaperId) =>
      WallpaperStore.resolveSelected(wallpaperId);

  ImageProvider _provider(File? file) {
    if (file != null) return FileImage(file);
    return const AssetImage(bundledWallpaper);
  }

  @override
  Widget build(BuildContext context) {
    final file = resolveFile(wallpaperId);
    final provider = _provider(file);

    Widget img({required BoxFit fit, double opacity = 1}) {
      final child = Image(
        image: provider,
        fit: fit,
        alignment: const Alignment(0, -0.06),
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => Image.asset(
          bundledWallpaper,
          fit: fit,
          errorBuilder: (_, __, ___) => const ColoredBox(
            color: Color(0xFF1A120E),
          ),
        ),
      );
      if (opacity >= 0.999) return child;
      return Opacity(opacity: opacity, child: child);
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        // Remplit tout l’écran (évite bandes noires sur formats bizarres)
        Positioned.fill(child: img(fit: BoxFit.fill, opacity: 0.55)),
        // Cadrage correct (cover paysage mural)
        Positioned.fill(child: img(fit: BoxFit.cover)),
        // Voile lisibilité
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: dimmed ? 0.48 : 0.34),
                  Colors.black.withValues(alpha: dimmed ? 0.18 : 0.16),
                  Colors.black.withValues(alpha: dimmed ? 0.58 : 0.46),
                ],
                stops: const [0.0, 0.45, 1.0],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Fond tableau de bord : wallpaper adaptatif + neige + contenu.
class PhotoBackdrop extends StatelessWidget {
  const PhotoBackdrop({
    super.key,
    required this.child,
    this.wallpaperId = '',
    this.snow = true,
  });

  final Widget child;
  final String wallpaperId;
  final bool snow;

  static const bundledWallpaper = AdaptiveWallpaper.bundledWallpaper;

  static File? resolveFile(String wallpaperId) =>
      AdaptiveWallpaper.resolveFile(wallpaperId);

  @override
  Widget build(BuildContext context) {
    final file = resolveFile(wallpaperId);
    return PhotoScope(
      photo: file,
      assetFallback: bundledWallpaper,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Isolé pour limiter les rebuilds/clinotements du fond.
          RepaintBoundary(
            child: AdaptiveWallpaper(wallpaperId: wallpaperId),
          ),
          if (snow)
            const RepaintBoundary(
              child: Snowfall(),
            ),
          child,
        ],
      ),
    );
  }
}
