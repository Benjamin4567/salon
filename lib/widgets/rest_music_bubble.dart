import 'dart:ui';

import 'package:flutter/material.dart';

import '../services/lyrics_service.dart';
import '../services/nest_music_service.dart';
import '../theme.dart';

/// Contrôleur musique sur l’écran de veille — large et tactile.
/// Visible uniquement s’il y a une lecture / piste en cours.
class RestMusicBubble extends StatefulWidget {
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

  /// Bouton « Paroles » (affiché seulement si paroles trouvées).
  final VoidCallback? onLyricsFullscreen;

  static bool shouldShow(NestPlayback? playback) {
    if (playback == null) return false;
    return playback.playing || playback.hasTrack;
  }

  @override
  State<RestMusicBubble> createState() => _RestMusicBubbleState();
}

class _RestMusicBubbleState extends State<RestMusicBubble> {
  static final _lyrics = LyricsService();
  String? _probeKey;
  bool _lyricsAvailable = false;
  bool _probing = false;

  @override
  void initState() {
    super.initState();
    _probeLyrics();
  }

  @override
  void didUpdateWidget(covariant RestMusicBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    final a = oldWidget.playback;
    final b = widget.playback;
    if (a.trackId != b.trackId ||
        a.title != b.title ||
        a.artist != b.artist ||
        a.durationMs != b.durationMs) {
      _probeLyrics();
    }
  }

  Future<void> _probeLyrics() async {
    if (widget.onLyricsFullscreen == null) {
      if (_lyricsAvailable) setState(() => _lyricsAvailable = false);
      return;
    }
    final p = widget.playback;
    final title = (p.title ?? '').trim();
    final artist = (p.artist ?? '').trim();
    if (title.isEmpty) {
      if (mounted) {
        setState(() {
          _lyricsAvailable = false;
          _probeKey = null;
        });
      }
      return;
    }
    final key = '${p.trackId ?? ''}|$title|$artist|${p.durationMs ?? 0}';
    if (key == _probeKey) return;
    _probeKey = key;
    _probing = true;
    final res = await _lyrics.fetch(
      title: title,
      artist: artist,
      album: p.album,
      durationMs: p.durationMs,
    );
    if (!mounted || _probeKey != key) return;
    setState(() {
      _probing = false;
      _lyricsAvailable = res != null && !res.isEmpty;
    });
  }

  @override
  Widget build(BuildContext context) {
    final playback = widget.playback;
    final art = playback.albumArtUrl;
    final playing = playback.playing;
    final title = (playback.title ?? '').trim().isEmpty
        ? 'Musique'
        : playback.title!.trim();
    final artist = (playback.artist ?? '').trim();
    final showParoles = widget.onLyricsFullscreen != null &&
        _lyricsAvailable &&
        !_probing;

    final radius = BorderRadius.circular(32);
    return Material(
      color: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 920, minHeight: 112),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: SalonTheme.softLift,
          ),
          child: ClipRRect(
            borderRadius: radius,
            clipBehavior: Clip.antiAlias,
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: radius,
                  color: SalonTheme.glass,
                  border: Border.all(color: SalonTheme.glassBorder),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.white.withValues(alpha: 0.10),
                      Colors.white.withValues(alpha: 0.03),
                      Colors.black.withValues(alpha: 0.22),
                    ],
                  ),
                ),
                child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 18, 14),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(22),
                    onTap: widget.onOpen,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 2,
                      ),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: SizedBox(
                              width: 84,
                              height: 84,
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
                          const SizedBox(width: 16),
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
                                    fontSize: 26,
                                    fontWeight: FontWeight.w600,
                                    height: 1.12,
                                  ),
                                ),
                                if (artist.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    artist,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: SalonTheme.uiFont,
                                      fontFamilyFallback:
                                          SalonTheme.fontFallbacks,
                                      color: Colors.white
                                          .withValues(alpha: 0.62),
                                      fontSize: 18,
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
                if (showParoles) ...[
                  const SizedBox(width: 10),
                  _ParolesChip(onTap: widget.onLyricsFullscreen!),
                ],
                const SizedBox(width: 10),
                _BubbleBtn(
                  icon: Icons.skip_previous_rounded,
                  onTap: widget.onPrevious,
                ),
                const SizedBox(width: 6),
                _BubbleBtn(
                  icon: playing
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                  onTap: widget.onPlayPause,
                  emphasize: true,
                ),
                const SizedBox(width: 6),
                _BubbleBtn(
                  icon: Icons.skip_next_rounded,
                  onTap: widget.onNext,
                ),
                if (widget.onStop != null) ...[
                  const SizedBox(width: 6),
                  _BubbleBtn(
                    icon: Icons.stop_rounded,
                    onTap: widget.onStop!,
                  ),
                ],
              ],
            ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ParolesChip extends StatelessWidget {
  const _ParolesChip({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Text(
            'Paroles',
            style: TextStyle(
              fontFamily: SalonTheme.uiFont,
              color: Colors.white.withValues(alpha: 0.92),
              fontWeight: FontWeight.w600,
              fontSize: 18,
              letterSpacing: 0.2,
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
        size: 36,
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
    final size = emphasize ? 72.0 : 60.0;
    return Material(
      color: emphasize
          ? SalonTheme.sand.withValues(alpha: 0.22)
          : Colors.white.withValues(alpha: 0.08),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(
            icon,
            size: emphasize ? 40 : 32,
            color: emphasize ? SalonTheme.sand : Colors.white,
          ),
        ),
      ),
    );
  }
}
