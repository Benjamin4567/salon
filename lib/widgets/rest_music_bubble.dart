import 'package:flutter/material.dart';

import '../services/nest_music_service.dart';
import '../theme.dart';

/// Contrôleur musique sur l’écran de veille — large et tactile.
/// Visible uniquement s’il y a une lecture / piste en cours.
class RestMusicBubble extends StatelessWidget {
  const RestMusicBubble({
    super.key,
    required this.playback,
    required this.onPlayPause,
    required this.onPrevious,
    required this.onNext,
    this.onStop,
    this.onOpen,
    this.onLyricsFullscreen,
  });

  final NestPlayback playback;
  final VoidCallback onPlayPause;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback? onStop;

  /// Tap hors boutons (pochette / titre) → page musique.
  final VoidCallback? onOpen;

  /// Bouton paroles plein écran (entre titre et contrôles).
  final VoidCallback? onLyricsFullscreen;

  static bool shouldShow(NestPlayback? playback) {
    if (playback == null) return false;
    return playback.playing || playback.hasTrack;
  }

  @override
  Widget build(BuildContext context) {
    final art = playback.albumArtUrl;
    final playing = playback.playing;
    final title = (playback.title ?? '').trim().isEmpty
        ? 'Musique'
        : playback.title!.trim();
    final artist = (playback.artist ?? '').trim();

    return Material(
      color: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640, minHeight: 88),
        // Pas de BackdropFilter : évite le flash transparent à l’entrée en veille.
        child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                color: SalonTheme.glass,
                border: Border.all(color: SalonTheme.glassBorder),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.white.withValues(alpha: 0.12),
                    Colors.white.withValues(alpha: 0.04),
                    Colors.black.withValues(alpha: 0.28),
                  ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35),
                    blurRadius: 22,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: onOpen,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 2,
                          ),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: SizedBox(
                                  width: 64,
                                  height: 64,
                                  child: art != null && art.isNotEmpty
                                      ? Image.network(
                                          art,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) =>
                                              const _ArtFallback(),
                                        )
                                      : const _ArtFallback(),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontFamily: SalonTheme.uiFont,
                                        fontFamilyFallback:
                                            SalonTheme.fontFallbacks,
                                        color: Colors.white,
                                        fontSize: 18,
                                        fontWeight: FontWeight.w600,
                                        height: 1.15,
                                      ),
                                    ),
                                    if (artist.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        artist,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: SalonTheme.uiFont,
                                          fontFamilyFallback:
                                              SalonTheme.fontFallbacks,
                                          color: Colors.white
                                              .withValues(alpha: 0.58),
                                          fontSize: 14,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (onLyricsFullscreen != null) ...[
                      const SizedBox(width: 4),
                      _BubbleBtn(
                        icon: Icons.mic_rounded,
                        onTap: onLyricsFullscreen!,
                        accent: true,
                      ),
                    ],
                    const SizedBox(width: 8),
                    _BubbleBtn(
                      icon: Icons.skip_previous_rounded,
                      onTap: onPrevious,
                    ),
                    const SizedBox(width: 4),
                    _BubbleBtn(
                      icon: playing
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      onTap: onPlayPause,
                      emphasize: true,
                    ),
                    const SizedBox(width: 4),
                    _BubbleBtn(
                      icon: Icons.skip_next_rounded,
                      onTap: onNext,
                    ),
                    if (onStop != null) ...[
                      const SizedBox(width: 4),
                      _BubbleBtn(
                        icon: Icons.stop_rounded,
                        onTap: onStop!,
                      ),
                    ],
                  ],
                ),
              ),
            ),
      ),
    );
  }
}

class _ArtFallback extends StatelessWidget {
  const _ArtFallback();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: SalonTheme.sand.withValues(alpha: 0.18),
      child: Icon(
        Icons.graphic_eq_rounded,
        color: SalonTheme.sand.withValues(alpha: 0.9),
        size: 28,
      ),
    );
  }
}

class _BubbleBtn extends StatelessWidget {
  const _BubbleBtn({
    required this.icon,
    required this.onTap,
    this.emphasize = false,
    this.accent = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool emphasize;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final size = emphasize ? 56.0 : 48.0;
    final bg = emphasize
        ? SalonTheme.sand.withValues(alpha: 0.2)
        : accent
            ? SalonTheme.accent.withValues(alpha: 0.22)
            : Colors.white.withValues(alpha: 0.06);
    final fg = emphasize
        ? SalonTheme.sand
        : accent
            ? SalonTheme.accent
            : Colors.white;
    return Material(
      color: bg,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(
            icon,
            size: emphasize ? 32 : 26,
            color: fg,
          ),
        ),
      ),
    );
  }
}
