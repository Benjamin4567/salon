import 'package:flutter/material.dart';

import '../services/nest_music_service.dart';
import '../theme.dart';

/// Bulle de contrôle musique sur l’écran de veille.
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
  });

  final NestPlayback playback;
  final VoidCallback onPlayPause;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback? onStop;

  /// Tap hors boutons (pochette / titre) → page musique.
  final VoidCallback? onOpen;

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
        constraints: const BoxConstraints(maxWidth: 520),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            color: const Color(0xF0121A28),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.16),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.4),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: onOpen,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: SizedBox(
                              width: 52,
                              height: 52,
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
                          const SizedBox(width: 12),
                          Flexible(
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
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (artist.isNotEmpty)
                                  Text(
                                    artist,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: SalonTheme.uiFont,
                                      fontFamilyFallback:
                                          SalonTheme.fontFallbacks,
                                      color: Colors.white.withValues(alpha: 0.55),
                                      fontSize: 13,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                _BubbleBtn(
                  icon: Icons.skip_previous_rounded,
                  onTap: onPrevious,
                ),
                _BubbleBtn(
                  icon: playing
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                  onTap: onPlayPause,
                  emphasize: true,
                ),
                _BubbleBtn(
                  icon: Icons.skip_next_rounded,
                  onTap: onNext,
                ),
                if (onStop != null)
                  _BubbleBtn(
                    icon: Icons.stop_rounded,
                    onTap: onStop!,
                  ),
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
        size: 24,
      ),
    );
  }
}

class _BubbleBtn extends StatelessWidget {
  const _BubbleBtn({
    required this.icon,
    required this.onTap,
    this.emphasize = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: emphasize
          ? SalonTheme.sand.withValues(alpha: 0.16)
          : Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(9),
          child: Icon(
            icon,
            size: emphasize ? 28 : 24,
            color: emphasize ? SalonTheme.sand : Colors.white,
          ),
        ),
      ),
    );
  }
}
