import 'dart:async';

import 'package:flutter/material.dart';

import '../services/lyrics_service.dart';
import '../services/nest_music_service.dart';
import '../theme.dart';
import 'chrome.dart';

enum _MusicSideMode { playlists, lyrics }

/// Page plein écran Spotify → Nest + navigateur de playlists.
class MusicPage extends StatefulWidget {
  const MusicPage({
    super.key,
    required this.playback,
    required this.busy,
    required this.nestName,
    required this.configured,
    required this.hasPlaylist,
    required this.onPlayPause,
    required this.onPrevious,
    required this.onNext,
    required this.onStop,
    required this.onStart,
    required this.onVolumeDown,
    required this.onVolumeUp,
    required this.onVolumeChanged,
    required this.onVolumeCommit,
    required this.loadPlaylists,
    required this.loadTracks,
    required this.onPlayPlaylist,
    required this.onPlayTrack,
    this.onDiagnose,
  });

  final NestPlayback? playback;
  final bool busy;
  final String nestName;
  final bool configured;
  final bool hasPlaylist;
  final VoidCallback onPlayPause;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onStop;
  final VoidCallback onStart;
  final VoidCallback onVolumeDown;
  final VoidCallback onVolumeUp;
  final ValueChanged<double> onVolumeChanged;
  final ValueChanged<double> onVolumeCommit;
  final Future<List<SpotifyPlaylist>> Function() loadPlaylists;
  final Future<List<SpotifyTrack>> Function(SpotifyPlaylist playlist)
      loadTracks;
  final Future<void> Function(SpotifyPlaylist playlist) onPlayPlaylist;
  final Future<void> Function(SpotifyPlaylist playlist, SpotifyTrack track)
      onPlayTrack;
  final VoidCallback? onDiagnose;

  @override
  State<MusicPage> createState() => _MusicPageState();
}

class _MusicPageState extends State<MusicPage> {
  List<SpotifyPlaylist> _playlists = const [];
  List<SpotifyTrack> _tracks = const [];
  SpotifyPlaylist? _open;
  bool _loadingPlaylists = false;
  bool _loadingTracks = false;
  String? _libraryError;
  bool _loadedOnce = false;
  _MusicSideMode _sideMode = _MusicSideMode.playlists;
  OverlayEntry? _lyricsOverlay;
  final _LyricsFsHost _fsHost = _LyricsFsHost();

  @override
  void initState() {
    super.initState();
    _syncFsHost();
    if (widget.configured) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadPlaylists());
    }
  }

  @override
  void didUpdateWidget(covariant MusicPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncFsHost();
    _lyricsOverlay?.markNeedsBuild();
    if (widget.configured && !_loadedOnce && !oldWidget.configured) {
      _loadPlaylists();
    }
  }

  @override
  void dispose() {
    _closeLyricsFullscreen();
    super.dispose();
  }

  void _syncFsHost() {
    _fsHost.playback = widget.playback;
    _fsHost.busy = widget.busy;
    _fsHost.nestName = widget.nestName;
    _fsHost.onPlayPause = widget.onPlayPause;
    _fsHost.onPrevious = widget.onPrevious;
    _fsHost.onNext = widget.onNext;
    _fsHost.onStop = widget.onStop;
    _fsHost.onVolumeChanged = widget.onVolumeChanged;
    _fsHost.onVolumeCommit = widget.onVolumeCommit;
    _fsHost.onClose = _closeLyricsFullscreen;
  }

  void _openLyricsFullscreen() {
    if (_lyricsOverlay != null) return;
    _syncFsHost();
    final overlay = Overlay.of(context, rootOverlay: true);
    _lyricsOverlay = OverlayEntry(
      builder: (ctx) => _LyricsFullscreenOverlay(host: _fsHost),
    );
    overlay.insert(_lyricsOverlay!);
  }

  void _closeLyricsFullscreen() {
    _lyricsOverlay?.remove();
    _lyricsOverlay = null;
  }

  Future<void> _loadPlaylists() async {
    if (!widget.configured) return;
    setState(() {
      _loadingPlaylists = true;
      _libraryError = null;
    });
    try {
      final list = await widget.loadPlaylists();
      if (!mounted) return;
      setState(() {
        _playlists = list;
        _loadedOnce = true;
        _open = null;
        _tracks = const [];
        _loadingPlaylists = false;
        _libraryError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _libraryError = '$e'.replaceFirst('Bad state: ', '');
        _loadingPlaylists = false;
      });
    }
  }

  Future<void> _openPlaylist(SpotifyPlaylist pl) async {
    setState(() {
      _open = pl;
      _loadingTracks = true;
      _libraryError = null;
      _tracks = const [];
    });
    // Spotify refuse /items sur les playlists seulement suivies (pas à toi).
    if (!pl.isLikedSongs && !pl.canBrowse) {
      if (!mounted) return;
      setState(() {
        _loadingTracks = false;
        _libraryError =
            'Playlist suivie : Spotify bloque la liste des titres. '
            'Tu peux quand même la lancer en entier.';
      });
      return;
    }
    try {
      final tracks = await widget.loadTracks(pl);
      if (!mounted) return;
      setState(() {
        _tracks = tracks;
        _loadingTracks = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _libraryError = '$e'.replaceFirst('Bad state: ', '');
        _loadingTracks = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.playback;
    final hasTrack = p?.hasTrack == true;
    final playing = p?.playing == true;
    final vol = p?.volume ?? 0.5;
    final volPct = (vol * 100).round();
    final art = p?.albumArtUrl;
    final err = p?.error;

    return GlassCard(
      glow: true,
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Musique',
                  style: TextStyle(
                    fontFamily: SalonTheme.displayFont,
                    fontSize: 24,
                    fontWeight: FontWeight.w300,
                    color: Colors.white,
                  ),
                ),
              ),
              _StatusPill(
                label: !widget.configured
                    ? 'Spotify à configurer'
                    : (p?.onNest == true
                        ? widget.nestName
                        : (p?.deviceName ?? widget.nestName)),
                ok: widget.configured && err == null,
                warn: widget.configured && p != null && !p.onNest && hasTrack,
              ),
              if (widget.busy) ...[
                const SizedBox(width: 10),
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ],
            ],
          ),
          if (err != null && err.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              err,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: SalonTheme.danger, fontSize: 12),
            ),
          ],
          const SizedBox(height: 10),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Lecteur
                Expanded(
                  flex: 5,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Center(
                          child: AspectRatio(
                            aspectRatio: 1,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(20),
                              child: art != null && art.isNotEmpty
                                  ? Image.network(
                                      art,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) =>
                                          const _ArtPlaceholder(),
                                    )
                                  : const _ArtPlaceholder(),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        hasTrack
                            ? (p!.title ?? 'Sans titre')
                            : (widget.configured
                                ? 'Rien en cours'
                                : 'Spotify non connecté'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: SalonTheme.displayFont,
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w300,
                        ),
                      ),
                      Text(
                        hasTrack
                            ? (p!.artist ?? '')
                            : 'Lance d’abord le Nest à la voix',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.5),
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _ProgressBar(
                        ratio: p?.progressRatio ?? 0,
                        progressMs: p?.progressMs,
                        durationMs: p?.durationMs,
                        active: hasTrack,
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          _BigCtrl(
                            icon: Icons.skip_previous_rounded,
                            onTap: hasTrack ? widget.onPrevious : null,
                          ),
                          const SizedBox(width: 8),
                          _BigCtrl(
                            icon: playing
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            onTap: hasTrack || playing
                                ? widget.onPlayPause
                                : widget.onStart,
                            emphasize: true,
                            size: 56,
                          ),
                          const SizedBox(width: 8),
                          _BigCtrl(
                            icon: Icons.skip_next_rounded,
                            onTap: hasTrack ? widget.onNext : null,
                          ),
                          const SizedBox(width: 8),
                          _BigCtrl(
                            icon: Icons.stop_rounded,
                            onTap:
                                hasTrack || playing ? widget.onStop : null,
                          ),
                          const Spacer(),
                          _ActionChip(
                            icon: Icons.cast_rounded,
                            label: 'Nest',
                            onTap: widget.onStart,
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          Icon(
                            Icons.volume_down_rounded,
                            color: Colors.white.withValues(alpha: 0.5),
                            size: 18,
                          ),
                          Expanded(
                            child: SliderTheme(
                              data: SliderTheme.of(context).copyWith(
                                trackHeight: 3,
                                thumbShape: const RoundSliderThumbShape(
                                  enabledThumbRadius: 7,
                                ),
                                overlayShape: const RoundSliderOverlayShape(
                                  overlayRadius: 12,
                                ),
                                activeTrackColor: SalonTheme.sand,
                                inactiveTrackColor:
                                    Colors.white.withValues(alpha: 0.12),
                                thumbColor: Colors.white,
                              ),
                              child: Slider(
                                value: vol.clamp(0.0, 1.0),
                                onChanged: widget.busy
                                    ? null
                                    : widget.onVolumeChanged,
                                onChangeEnd: widget.busy
                                    ? null
                                    : widget.onVolumeCommit,
                              ),
                            ),
                          ),
                          Text(
                            '$volPct%',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.65),
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                          if (widget.onDiagnose != null)
                            IconButton(
                              onPressed:
                                  widget.busy ? null : widget.onDiagnose,
                              icon: const Icon(
                                Icons.health_and_safety_rounded,
                                size: 18,
                              ),
                              color: Colors.white54,
                              tooltip: 'Diagnostiquer',
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                // Playlists ou paroles
                Expanded(
                  flex: 6,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _SideModeTabs(
                        mode: _sideMode,
                        onChanged: (m) => setState(() => _sideMode = m),
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: _sideMode == _MusicSideMode.lyrics
                            ? _LyricsPanel(
                                playback: widget.playback,
                                onFullscreen: _openLyricsFullscreen,
                              )
                            : _LibraryPanel(
                                configured: widget.configured,
                                busy: widget.busy,
                                playlists: _playlists,
                                tracks: _tracks,
                                open: _open,
                                loadingPlaylists: _loadingPlaylists,
                                loadingTracks: _loadingTracks,
                                error: _libraryError,
                                onRefresh: _loadPlaylists,
                                onBack: () => setState(() {
                                  _open = null;
                                  _tracks = const [];
                                  _libraryError = null;
                                }),
                                onOpenPlaylist: _openPlaylist,
                                onPlayPlaylist: (pl) =>
                                    widget.onPlayPlaylist(pl),
                                onPlayTrack: (pl, t) =>
                                    widget.onPlayTrack(pl, t),
                              ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LibraryPanel extends StatelessWidget {
  const _LibraryPanel({
    required this.configured,
    required this.busy,
    required this.playlists,
    required this.tracks,
    required this.open,
    required this.loadingPlaylists,
    required this.loadingTracks,
    required this.error,
    required this.onRefresh,
    required this.onBack,
    required this.onOpenPlaylist,
    required this.onPlayPlaylist,
    required this.onPlayTrack,
  });

  final bool configured;
  final bool busy;
  final List<SpotifyPlaylist> playlists;
  final List<SpotifyTrack> tracks;
  final SpotifyPlaylist? open;
  final bool loadingPlaylists;
  final bool loadingTracks;
  final String? error;
  final VoidCallback onRefresh;
  final VoidCallback onBack;
  final ValueChanged<SpotifyPlaylist> onOpenPlaylist;
  final Future<void> Function(SpotifyPlaylist) onPlayPlaylist;
  final Future<void> Function(SpotifyPlaylist, SpotifyTrack) onPlayTrack;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (open != null)
                IconButton(
                  onPressed: onBack,
                  icon: const Icon(Icons.arrow_back_rounded, size: 20),
                  color: Colors.white70,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                ),
              Expanded(
                child: Text(
                  open?.name ?? 'Mes playlists',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
              ),
              if (open != null)
                IconButton(
                  onPressed: busy ? null : () => onPlayPlaylist(open!),
                  icon: const Icon(Icons.play_circle_fill_rounded, size: 26),
                  color: SalonTheme.sand,
                  tooltip: 'Tout lire',
                ),
              IconButton(
                onPressed: loadingPlaylists ? null : onRefresh,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                color: Colors.white54,
                tooltip: 'Actualiser',
              ),
            ],
          ),
          if (error != null) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                error!,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: error!.startsWith('Peu de')
                      ? Colors.white54
                      : SalonTheme.danger,
                  fontSize: 11,
                  height: 1.3,
                ),
              ),
            ),
          ],
          if (!configured)
            Expanded(
              child: Center(
                child: Text(
                  'Connecte Spotify sur http://salon.local:8080',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.45),
                  ),
                ),
              ),
            )
          else if (open == null) ...[
            if (loadingPlaylists)
              const Expanded(
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              )
            else
              Expanded(
                child: playlists.isEmpty
                    ? Center(
                        child: Text(
                          'Aucune playlist',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.45),
                          ),
                        ),
                      )
                    : ListView.separated(
                        itemCount: playlists.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 6),
                        itemBuilder: (context, i) {
                          final pl = playlists[i];
                          return _PlaylistTile(
                            playlist: pl,
                            onOpen: () => onOpenPlaylist(pl),
                            onPlay: busy ? null : () => onPlayPlaylist(pl),
                          );
                        },
                      ),
              ),
          ] else ...[
            if (loadingTracks)
              const Expanded(
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              )
            else
              Expanded(
                child: tracks.isEmpty
                    ? Center(
                        child: Text(
                          'Playlist vide',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.45),
                          ),
                        ),
                      )
                    : ListView.separated(
                        itemCount: tracks.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 4),
                        itemBuilder: (context, i) {
                          final t = tracks[i];
                          return _TrackTile(
                            track: t,
                            index: i + 1,
                            onPlay: busy
                                ? null
                                : () => onPlayTrack(open!, t),
                          );
                        },
                      ),
              ),
          ],
        ],
      ),
    );
  }
}

class _PlaylistTile extends StatelessWidget {
  const _PlaylistTile({
    required this.playlist,
    required this.onOpen,
    required this.onPlay,
  });

  final SpotifyPlaylist playlist;
  final VoidCallback onOpen;
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.05),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 6, 8),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: playlist.isLikedSongs
                      ? ColoredBox(
                          color: SalonTheme.accent.withValues(alpha: 0.35),
                          child: const Icon(
                            Icons.favorite_rounded,
                            color: Colors.white,
                            size: 22,
                          ),
                        )
                      : (playlist.imageUrl != null
                          ? Image.network(
                              playlist.imageUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => ColoredBox(
                                color: Colors.white.withValues(alpha: 0.08),
                                child: const Icon(
                                  Icons.queue_music_rounded,
                                  color: Colors.white54,
                                ),
                              ),
                            )
                          : ColoredBox(
                              color: Colors.white.withValues(alpha: 0.08),
                              child: const Icon(
                                Icons.queue_music_rounded,
                                color: Colors.white54,
                              ),
                            )),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      playlist.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      playlist.isLikedSongs
                          ? 'Bibliothèque'
                          : (playlist.canBrowse
                              ? '${playlist.trackCount} titres'
                              : 'Suivie — lecture seule'),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.45),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onPlay,
                icon: const Icon(Icons.play_arrow_rounded),
                color: SalonTheme.sand,
                tooltip: 'Lire sur Nest',
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: Colors.white.withValues(alpha: 0.35),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TrackTile extends StatelessWidget {
  const _TrackTile({
    required this.track,
    required this.index,
    required this.onPlay,
  });

  final SpotifyTrack track;
  final int index;
  final VoidCallback? onPlay;

  String _fmt(int ms) {
    final s = (ms / 1000).floor();
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPlay,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
          child: Row(
            children: [
              SizedBox(
                width: 28,
                child: Text(
                  '$index',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.35),
                    fontSize: 12,
                  ),
                ),
              ),
              if (track.albumArtUrl != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Image.network(
                    track.albumArtUrl!,
                    width: 36,
                    height: 36,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox(
                      width: 36,
                      height: 36,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      track.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      track.artists,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.45),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                _fmt(track.durationMs),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.35),
                  fontSize: 11,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.play_arrow_rounded,
                color: SalonTheme.sand.withValues(alpha: 0.85),
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ArtPlaceholder extends StatelessWidget {
  const _ArtPlaceholder();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            SalonTheme.sand.withValues(alpha: 0.25),
            const Color(0xFF1A2436),
          ],
        ),
      ),
      child: Center(
        child: Icon(
          Icons.music_note_rounded,
          size: 64,
          color: Colors.white.withValues(alpha: 0.35),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.label,
    required this.ok,
    this.warn = false,
  });

  final String label;
  final bool ok;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final color = !ok
        ? SalonTheme.danger
        : (warn ? const Color(0xFFFFB347) : SalonTheme.sand);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            warn
                ? Icons.cast_connected_rounded
                : (ok ? Icons.speaker_rounded : Icons.warning_amber_rounded),
            size: 14,
            color: color,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({
    required this.ratio,
    required this.progressMs,
    required this.durationMs,
    required this.active,
  });

  final double ratio;
  final int? progressMs;
  final int? durationMs;
  final bool active;

  String _fmt(int? ms) {
    if (ms == null) return '–:––';
    final s = (ms / 1000).floor();
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: active ? ratio : 0,
            minHeight: 4,
            backgroundColor: Colors.white.withValues(alpha: 0.1),
            color: SalonTheme.sand,
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Text(
              _fmt(progressMs),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.4),
                fontSize: 10,
              ),
            ),
            const Spacer(),
            Text(
              _fmt(durationMs),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.4),
                fontSize: 10,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _BigCtrl extends StatelessWidget {
  const _BigCtrl({
    required this.icon,
    this.onTap,
    this.emphasize = false,
    this.size = 48,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final bool emphasize;
  final double size;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Material(
      color: emphasize
          ? SalonTheme.sand.withValues(alpha: enabled ? 0.22 : 0.08)
          : Colors.white.withValues(alpha: enabled ? 0.08 : 0.03),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(
            icon,
            size: emphasize ? 30 : 24,
            color: enabled
                ? (emphasize ? SalonTheme.sand : Colors.white)
                : Colors.white24,
          ),
        ),
      ),
    );
  }
}

class _ActionChip extends StatelessWidget {
  const _ActionChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: SalonTheme.accent.withValues(alpha: 0.18),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: const Color(0xFFB3D0FF)),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  color: Color(0xFFB3D0FF),
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Overlay plein écran (dans la page) pendant un chargement.
class MusicLoadingOverlay extends StatelessWidget {
  const MusicLoadingOverlay({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: AbsorbPointer(
        child: ColoredBox(
          color: Colors.black.withValues(alpha: 0.55),
          child: Center(
            child: MusicLoadingCard(message: message),
          ),
        ),
      ),
    );
  }
}

class MusicLoadingCard extends StatelessWidget {
  const MusicLoadingCard({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF151922),
      elevation: 12,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 22, 28, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 36,
              height: 36,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                color: SalonTheme.sand,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Guide l’utilisateur pour activer le Nest dans Spotify Connect.
Future<bool> showNestActivationWaitDialog(
  BuildContext context, {
  required String nestName,
  String? detail,
  required Future<bool> Function() waitUntilVisible,
}) async {
  if (!context.mounted) return false;

  var cancelled = false;
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    useRootNavigator: true,
    builder: (ctx) => AlertDialog(
      backgroundColor: const Color(0xFF151922),
      title: Text(
        'Active « $nestName »',
        style: const TextStyle(color: Colors.white),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Le Nest est réveillé, mais Spotify ne le voit pas encore.\n\n'
            'Dis près du Nest :\n'
            '« Ok Google, joue Spotify »\n\n'
            'Ou caste depuis l’app Spotify téléphone vers « $nestName ».',
            style: const TextStyle(
              color: SalonTheme.muted,
              height: 1.35,
            ),
          ),
          if ((detail ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              detail!.trim(),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.4),
                fontSize: 12,
              ),
            ),
          ],
          const SizedBox(height: 18),
          const Row(
            children: [
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: SalonTheme.sand,
                ),
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'En attente du Nest dans Spotify…',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () {
            cancelled = true;
            Navigator.pop(ctx);
          },
          child: const Text('Annuler'),
        ),
      ],
    ),
  );

  final ok = await waitUntilVisible();
  if (context.mounted && !cancelled) {
    Navigator.of(context, rootNavigator: true).pop();
  }
  if (cancelled) return false;
  return ok;
}

/// Demande sur quel Nest / enceinte diffuser.
Future<NestSpeaker?> showNestSpeakerPicker(
  BuildContext context, {
  required Future<List<NestSpeaker>> Function() loadSpeakers,
  String? preferredName,
}) async {
  if (!context.mounted) return null;

  showDialog<void>(
    context: context,
    barrierDismissible: false,
    useRootNavigator: true,
    builder: (ctx) => const PopScope(
      canPop: false,
      child: Center(
        child: MusicLoadingCard(message: 'Recherche des Nest…'),
      ),
    ),
  );

  List<NestSpeaker> speakers = const [];
  String? loadError;
  try {
    speakers = await loadSpeakers();
  } catch (e) {
    loadError = '$e'.replaceFirst('Bad state: ', '');
  } finally {
    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
    }
  }
  if (!context.mounted) return null;

  if (loadError != null) {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF151922),
        title: const Text(
          'Appareils Nest',
          style: TextStyle(color: Colors.white),
        ),
        content: Text(
          loadError!,
          style: const TextStyle(color: SalonTheme.danger),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    return null;
  }

  if (speakers.isEmpty) {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF151922),
        title: const Text(
          'Aucun Nest trouvé',
          style: TextStyle(color: Colors.white),
        ),
        content: const Text(
          'Aucun Google Nest / Chromecast sur le Wi‑Fi.\n'
          'Vérifie qu’il est allumé, puis réessaie.',
          style: TextStyle(color: SalonTheme.muted, height: 1.35),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    return null;
  }

  final pref = (preferredName ?? '').trim().toLowerCase();
  return showDialog<NestSpeaker>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: const Color(0xFF151922),
      title: const Text(
        'Où écouter ?',
        style: TextStyle(color: Colors.white),
      ),
      content: SizedBox(
        width: 420,
        child: ListView.separated(
          shrinkWrap: true,
          itemCount: speakers.length,
          separatorBuilder: (_, __) => Divider(
            height: 1,
            color: Colors.white.withValues(alpha: 0.08),
          ),
          itemBuilder: (context, i) {
            final s = speakers[i];
            final selected = pref.isNotEmpty &&
                s.name.toLowerCase().contains(pref);
            return ListTile(
              leading: Icon(
                Icons.speaker_group_rounded,
                color: selected ? SalonTheme.sand : Colors.white70,
              ),
              title: Text(
                s.name,
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
              subtitle: Text(
                s.subtitle,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.45),
                  fontSize: 12,
                ),
              ),
              trailing: s.active
                  ? const Text(
                      'actif',
                      style: TextStyle(
                        color: SalonTheme.sand,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    )
                  : null,
              onTap: () => Navigator.pop(ctx, s),
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Annuler'),
        ),
      ],
    ),
  );
}

/// Popup modal (dialog) pendant une action async.
Future<T?> showMusicLoadingPopup<T>(
  BuildContext context, {
  required String message,
  required Future<T> Function() action,
  void Function(String error)? onError,
}) async {
  if (!context.mounted) return null;
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    useRootNavigator: true,
    builder: (ctx) => PopScope(
      canPop: false,
      child: Center(child: MusicLoadingCard(message: message)),
    ),
  );
  try {
    final result = await action();
    return result;
  } catch (e) {
    onError?.call('$e'.replaceFirst('Bad state: ', ''));
    return null;
  } finally {
    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
    }
  }
}

Future<void> showMusicDiagnoseDialog(
  BuildContext context,
  Future<Map<String, dynamic>> Function() diagnose,
) async {
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => const AlertDialog(
      backgroundColor: Color(0xFF151922),
      content: SizedBox(
        height: 80,
        child: Center(child: CircularProgressIndicator()),
      ),
    ),
  );
  try {
    final data = await diagnose();
    if (!context.mounted) return;
    Navigator.of(context, rootNavigator: true).pop();
    final wake = data['wake'];
    final token = data['token'];
    final devices = data['devices'];
    final lines = <String>[
      'Nest : ${data['nestName']}',
      'Token : $token',
      if (data['rememberedDeviceId'] != null &&
          '${data['rememberedDeviceId']}'.isNotEmpty)
        'Id mémorisé : ${data['rememberedDeviceId']}',
      if (wake is Map)
        'Réveil Cast : ${wake['ok'] == true ? 'OK' : wake['error']}',
      if (devices is List)
        'Appareils Spotify : ${devices.length}'
      else if (data['devicesError'] != null)
        'Appareils : ${data['devicesError']}',
    ];
    if (devices is List) {
      for (final d in devices.take(6)) {
        if (d is Map) {
          lines.add(
            ' · ${d['name']} (${d['type']}'
            '${d['is_active'] == true ? ', actif' : ''})',
          );
        }
      }
    }
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF151922),
        title: const Text(
          'Diagnostic musique',
          style: TextStyle(color: Colors.white),
        ),
        content: SingleChildScrollView(
          child: Text(
            lines.join('\n'),
            style: const TextStyle(color: SalonTheme.muted, height: 1.4),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  } catch (e) {
    if (!context.mounted) return;
    Navigator.of(context, rootNavigator: true).pop();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF151922),
        title: const Text('Diagnostic', style: TextStyle(color: Colors.white)),
        content:
            Text('$e', style: const TextStyle(color: SalonTheme.danger)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}

class _SideModeTabs extends StatelessWidget {
  const _SideModeTabs({required this.mode, required this.onChanged});

  final _MusicSideMode mode;
  final ValueChanged<_MusicSideMode> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget tab(String label, IconData icon, _MusicSideMode value) {
      final on = mode == value;
      return Expanded(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => onChanged(value),
            borderRadius: BorderRadius.circular(12),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: on
                    ? Colors.white.withValues(alpha: 0.12)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: on
                      ? Colors.white.withValues(alpha: 0.22)
                      : Colors.white.withValues(alpha: 0.06),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 16, color: on ? SalonTheme.sand : Colors.white54),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: TextStyle(
                      color: on ? Colors.white : Colors.white60,
                      fontWeight: on ? FontWeight.w600 : FontWeight.w500,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        tab('Playlists', Icons.queue_music_rounded, _MusicSideMode.playlists),
        const SizedBox(width: 8),
        tab('Paroles', Icons.notes_rounded, _MusicSideMode.lyrics),
      ],
    );
  }
}

/// Spotify progress est souvent un peu en retard → avance légère des paroles.
const int _kLyricsLeadMs = 450;

class _LyricsFsHost {
  NestPlayback? playback;
  bool busy = false;
  String nestName = 'Nest';
  VoidCallback? onPlayPause;
  VoidCallback? onPrevious;
  VoidCallback? onNext;
  VoidCallback? onStop;
  ValueChanged<double>? onVolumeChanged;
  ValueChanged<double>? onVolumeCommit;
  VoidCallback? onClose;
}

class _LyricsPanel extends StatelessWidget {
  const _LyricsPanel({
    required this.playback,
    required this.onFullscreen,
  });

  final NestPlayback? playback;
  final VoidCallback onFullscreen;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Paroles',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
              ),
              IconButton(
                onPressed: onFullscreen,
                icon: const Icon(Icons.fullscreen_rounded, size: 20),
                color: Colors.white70,
                tooltip: 'Plein écran',
              ),
            ],
          ),
          Expanded(
            child: _SyncedLyricsView(
              playback: playback,
              compact: true,
            ),
          ),
        ],
      ),
    );
  }
}

class _SyncedLyricsView extends StatefulWidget {
  const _SyncedLyricsView({
    required this.playback,
    this.compact = false,
  });

  final NestPlayback? playback;
  final bool compact;

  @override
  State<_SyncedLyricsView> createState() => _SyncedLyricsViewState();
}

class _SyncedLyricsViewState extends State<_SyncedLyricsView> {
  final _lyrics = LyricsService();
  final _scroll = ScrollController();
  LyricsResult? _result;
  String? _error;
  bool _loading = false;
  String? _fetchKey;
  int _localProgressMs = 0;
  DateTime? _anchorAt;
  int _anchorProgressMs = 0;
  bool _anchorPlaying = false;
  Timer? _tick;
  int _activeIndex = -1;
  static const double _lineExtentCompact = 44;
  static const double _lineExtentFull = 64;

  double get _lineExtent =>
      widget.compact ? _lineExtentCompact : _lineExtentFull;

  @override
  void initState() {
    super.initState();
    _reanchor(fetch: true);
    _tick = Timer.periodic(const Duration(milliseconds: 100), (_) => _onTick());
  }

  @override
  void didUpdateWidget(covariant _SyncedLyricsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldP = oldWidget.playback;
    final p = widget.playback;
    final trackChanged = oldP?.trackId != p?.trackId ||
        oldP?.title != p?.title ||
        oldP?.artist != p?.artist;
    if (trackChanged) {
      _reanchor(fetch: true);
      return;
    }
    final server = p?.progressMs ?? 0;
    final playingChanged = (oldP?.playing == true) != (p?.playing == true);
    // Seek / resync Spotify seulement si écart important.
    if (playingChanged || (server - _localProgressMs).abs() > 1200) {
      _reanchor(fetch: false);
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  void _reanchor({required bool fetch}) {
    final p = widget.playback;
    final progress = p?.progressMs ?? 0;
    _anchorProgressMs = progress;
    _anchorAt = DateTime.now();
    _anchorPlaying = p?.playing == true;
    _localProgressMs = progress;
    if (fetch) {
      _fetchIfNeeded();
    } else {
      _updateActive(_effectiveProgress(progress));
    }
  }

  int _effectiveProgress(int progressMs) =>
      (progressMs + _kLyricsLeadMs).clamp(0, 1 << 30);

  void _onTick() {
    final p = widget.playback;
    if (p == null) return;
    if (!p.playing || !_anchorPlaying) {
      _localProgressMs = p.progressMs ?? _localProgressMs;
      _updateActive(_effectiveProgress(_localProgressMs));
      return;
    }
    final anchor = _anchorAt;
    if (anchor == null) return;
    final elapsed = DateTime.now().difference(anchor).inMilliseconds;
    var next = _anchorProgressMs + elapsed;
    final dur = p.durationMs;
    if (dur != null && dur > 0) next = next.clamp(0, dur);
    _localProgressMs = next;
    _updateActive(_effectiveProgress(next));
  }

  Future<void> _fetchIfNeeded() async {
    final p = widget.playback;
    final title = (p?.title ?? '').trim();
    final artist = (p?.artist ?? '').trim();
    if (title.isEmpty) {
      setState(() {
        _result = null;
        _error = null;
        _fetchKey = null;
        _loading = false;
        _activeIndex = -1;
      });
      return;
    }
    final key = '${p?.trackId ?? ''}|$title|$artist|${p?.durationMs ?? 0}';
    if (key == _fetchKey && (_result != null || _loading)) return;
    _fetchKey = key;
    setState(() {
      _loading = true;
      _error = null;
      _result = null;
      _activeIndex = -1;
    });
    final res = await _lyrics.fetch(
      title: title,
      artist: artist,
      album: p?.album,
      durationMs: p?.durationMs,
    );
    if (!mounted || _fetchKey != key) return;
    setState(() {
      _loading = false;
      _result = res;
      if (res == null || res.isEmpty) {
        _error = 'Paroles introuvables pour ce titre';
      }
    });
    _updateActive(_effectiveProgress(_localProgressMs));
  }

  void _updateActive(int progressMs) {
    final res = _result;
    if (res == null || res.isEmpty) return;
    if (!res.synced) {
      if (_activeIndex != 0) setState(() => _activeIndex = 0);
      return;
    }
    var idx = 0;
    for (var i = 0; i < res.lines.length; i++) {
      if (res.lines[i].timeMs <= progressMs) {
        idx = i;
      } else {
        break;
      }
    }
    if (idx == _activeIndex) return;
    setState(() => _activeIndex = idx);
    _scrollActiveToCenter(idx);
  }

  void _scrollActiveToCenter(int idx) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final viewH = _scroll.position.viewportDimension;
      final pad = (viewH / 2) - (_lineExtent / 2);
      final target = (idx * _lineExtent);
      // padding vertical = pad → offset 0 place line 0 au centre ;
      // target = idx * extent centre la ligne idx.
      // Avec padding vertical = demi-viewport, offset = idx * extent centre la ligne.
      final _ = pad;
      _scroll.animateTo(
        target.clamp(0.0, _scroll.position.maxScrollExtent),
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final hasTrack = widget.playback?.hasTrack == true;
    if (!hasTrack) {
      return Center(
        child: Text(
          'Lance une piste pour voir les paroles',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.45),
            fontSize: widget.compact ? 14 : 18,
          ),
        ),
      );
    }
    if (_loading) {
      return const Center(
        child: SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white.withValues(alpha: 0.5)),
              ),
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: () {
                  _fetchKey = null;
                  _fetchIfNeeded();
                },
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Réessayer'),
              ),
            ],
          ),
        ),
      );
    }
    final lines = _result?.lines ?? const <LyricsLine>[];
    if (lines.isEmpty) {
      return Center(
        child: Text(
          'Aucune parole',
          style: TextStyle(color: Colors.white.withValues(alpha: 0.45)),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final pad = (constraints.maxHeight / 2) - (_lineExtent / 2);
        return ListView.builder(
          controller: _scroll,
          itemCount: lines.length,
          itemExtent: _lineExtent,
          padding: EdgeInsets.symmetric(vertical: pad.clamp(0, 4000)),
          itemBuilder: (context, i) {
            final active = i == _activeIndex;
            final near = (i - _activeIndex).abs() <= 1;
            final baseSize = widget.compact ? 15.0 : 22.0;
            final activeSize = widget.compact ? 22.0 : 34.0;
            return Align(
              alignment: Alignment.center,
              child: AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 180),
                style: TextStyle(
                  fontFamily: SalonTheme.displayFont,
                  fontSize: active ? activeSize : baseSize,
                  fontWeight: active ? FontWeight.w500 : FontWeight.w300,
                  height: 1.25,
                  color: active
                      ? Colors.white
                      : Colors.white.withValues(alpha: near ? 0.5 : 0.22),
                ),
                child: Text(
                  lines[i].text,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _LyricsFullscreenOverlay extends StatelessWidget {
  const _LyricsFullscreenOverlay({required this.host});

  final _LyricsFsHost host;

  @override
  Widget build(BuildContext context) {
    final p = host.playback;
    final hasTrack = p?.hasTrack == true;
    final vol = (p?.volume ?? 0.5).clamp(0.0, 1.0);
    final volPct = (vol * 100).round();
    final art = p?.albumArtUrl;

    return Material(
      color: const Color(0xE6080C14),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Paroles',
                      style: TextStyle(
                        fontFamily: SalonTheme.displayFont,
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w300,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: host.onClose,
                    icon: const Icon(Icons.close_fullscreen_rounded),
                    color: Colors.white70,
                    tooltip: 'Quitter le plein écran',
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: _SyncedLyricsView(
                  playback: p,
                  compact: false,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(20),
                  border:
                      Border.all(color: Colors.white.withValues(alpha: 0.1)),
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        width: 64,
                        height: 64,
                        child: art != null && art.isNotEmpty
                            ? Image.network(art, fit: BoxFit.cover)
                            : Container(
                                color: Colors.white10,
                                child: const Icon(
                                  Icons.album_rounded,
                                  color: Colors.white38,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            hasTrack ? (p!.title ?? 'Sans titre') : 'Rien en cours',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            hasTrack
                                ? (p!.artist ?? '')
                                : host.nestName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.5),
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 6),
                          _ProgressBar(
                            ratio: p?.progressRatio ?? 0,
                            progressMs: p?.progressMs,
                            durationMs: p?.durationMs,
                            active: hasTrack,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _BigCtrl(
                      icon: Icons.skip_previous_rounded,
                      onTap: hasTrack ? host.onPrevious : null,
                    ),
                    _BigCtrl(
                      icon: p?.playing == true
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      onTap: hasTrack ? host.onPlayPause : null,
                      emphasize: true,
                      size: 56,
                    ),
                    _BigCtrl(
                      icon: Icons.skip_next_rounded,
                      onTap: hasTrack ? host.onNext : null,
                    ),
                    _BigCtrl(
                      icon: Icons.stop_rounded,
                      onTap: hasTrack ? host.onStop : null,
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 120,
                      child: Row(
                        children: [
                          const Icon(Icons.volume_down_rounded,
                              size: 16, color: Colors.white54),
                          Expanded(
                            child: SliderTheme(
                              data: SliderTheme.of(context).copyWith(
                                trackHeight: 3,
                                thumbShape: const RoundSliderThumbShape(
                                  enabledThumbRadius: 6,
                                ),
                              ),
                              child: Slider(
                                value: vol,
                                onChanged: host.busy
                                    ? null
                                    : (v) => host.onVolumeChanged?.call(v),
                                onChangeEnd: host.busy
                                    ? null
                                    : (v) => host.onVolumeCommit?.call(v),
                              ),
                            ),
                          ),
                          Text(
                            '$volPct%',
                            style: const TextStyle(
                              color: Colors.white54,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


