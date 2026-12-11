import 'dart:async';

import 'package:flutter/material.dart';

import '../services/lyrics_service.dart';
import '../services/nest_music_service.dart';
import '../theme.dart';

/// Avance les paroles : le progress Spotify est souvent en retard.
const int kLyricsLeadMs = 950;

/// Plein écran paroles (style Spotify) — contrôles en bas, pas de veille côté dashboard.
class LyricsFullscreen extends StatelessWidget {
  const LyricsFullscreen({
    super.key,
    required this.playback,
    required this.onClose,
    required this.onPlayPause,
    required this.onPrevious,
    required this.onNext,
    this.onStop,
    this.busy = false,
    this.onVolumeChanged,
    this.onVolumeCommit,
  });

  final NestPlayback? playback;
  final VoidCallback onClose;
  final VoidCallback onPlayPause;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback? onStop;
  final bool busy;
  final ValueChanged<double>? onVolumeChanged;
  final ValueChanged<double>? onVolumeCommit;

  @override
  Widget build(BuildContext context) {
    final p = playback;
    final hasTrack = p?.hasTrack == true;
    final vol = (p?.volume ?? 0.5).clamp(0.0, 1.0);
    final art = p?.albumArtUrl;

    return Material(
      color: const Color(0xF50A0E16),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
              child: Row(
                children: [
                  IconButton(
                    onPressed: onClose,
                    icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 32),
                    color: Colors.white70,
                    tooltip: 'Fermer',
                  ),
                  const Spacer(),
                  Text(
                    hasTrack ? 'Paroles' : 'Musique',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.55),
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const Spacer(),
                  const SizedBox(width: 48),
                ],
              ),
            ),
            Expanded(
              child: SyncedLyricsView(
                playback: playback,
                compact: false,
                enabled: true,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  color: SalonTheme.glass,
                  border: Border.all(color: SalonTheme.glassBorder),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.white.withValues(alpha: 0.12),
                      Colors.white.withValues(alpha: 0.04),
                      Colors.black.withValues(alpha: 0.35),
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.4),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: SizedBox(
                              width: 52,
                              height: 52,
                              child: art != null && art.isNotEmpty
                                  ? Image.network(
                                      art,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) =>
                                          const _FsArtFallback(),
                                    )
                                  : const _FsArtFallback(),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  hasTrack
                                      ? (p!.title ?? 'Sans titre')
                                      : 'Rien en cours',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  hasTrack ? (p!.artist ?? '') : '',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.5),
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.mic_rounded,
                            color: SalonTheme.accent.withValues(alpha: 0.95),
                            size: 22,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _FsProgress(
                        ratio: p?.progressRatio ?? 0,
                        progressMs: p?.progressMs,
                        durationMs: p?.durationMs,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _FsBtn(
                            icon: Icons.skip_previous_rounded,
                            onTap: hasTrack ? onPrevious : null,
                          ),
                          const SizedBox(width: 10),
                          _FsBtn(
                            icon: p?.playing == true
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            onTap: hasTrack ? onPlayPause : null,
                            emphasize: true,
                          ),
                          const SizedBox(width: 10),
                          _FsBtn(
                            icon: Icons.skip_next_rounded,
                            onTap: hasTrack ? onNext : null,
                          ),
                          if (onStop != null) ...[
                            const SizedBox(width: 10),
                            _FsBtn(
                              icon: Icons.stop_rounded,
                              onTap: hasTrack ? onStop : null,
                            ),
                          ],
                          if (onVolumeChanged != null &&
                              onVolumeCommit != null) ...[
                            const SizedBox(width: 16),
                            Icon(Icons.volume_down_rounded,
                                size: 18,
                                color: Colors.white.withValues(alpha: 0.45)),
                            SizedBox(
                              width: 110,
                              child: SliderTheme(
                                data: SliderTheme.of(context).copyWith(
                                  trackHeight: 2.5,
                                  thumbShape: const RoundSliderThumbShape(
                                    enabledThumbRadius: 6,
                                  ),
                                  overlayShape: const RoundSliderOverlayShape(
                                    overlayRadius: 12,
                                  ),
                                ),
                                child: Slider(
                                  value: vol,
                                  onChanged: busy ? null : onVolumeChanged,
                                  onChangeEnd: busy ? null : onVolumeCommit,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SyncedLyricsView extends StatefulWidget {
  const SyncedLyricsView({
    super.key,
    required this.playback,
    this.compact = true,
    this.enabled = true,
  });

  final NestPlayback? playback;
  final bool compact;
  final bool enabled;

  @override
  State<SyncedLyricsView> createState() => _SyncedLyricsViewState();
}

class _SyncedLyricsViewState extends State<SyncedLyricsView> {
  static final _lyrics = LyricsService();
  final _scroll = ScrollController();
  LyricsResult? _result;
  String? _message;
  bool _loading = false;
  String? _fetchKey;
  int _localProgressMs = 0;
  DateTime? _anchorAt;
  int _anchorProgressMs = 0;
  bool _anchorPlaying = false;
  Timer? _tick;
  int _activeIndex = -1;
  bool _scrolling = false;

  double get _lineExtent => widget.compact ? 48.0 : 72.0;

  @override
  void initState() {
    super.initState();
    _reanchor(fetch: true);
    _armTick();
  }

  @override
  void didUpdateWidget(covariant SyncedLyricsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enabled != widget.enabled) {
      _armTick();
    }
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
    if (playingChanged || (server - _localProgressMs).abs() > 1500) {
      _reanchor(fetch: false);
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  void _armTick() {
    _tick?.cancel();
    if (!widget.enabled) return;
    // 250 ms : assez fluide, beaucoup moins lourd pour le Pi.
    _tick = Timer.periodic(const Duration(milliseconds: 250), (_) => _onTick());
  }

  void _reanchor({required bool fetch}) {
    final p = widget.playback;
    final progress = p?.progressMs ?? 0;
    _anchorProgressMs = progress;
    _anchorAt = DateTime.now();
    _anchorPlaying = p?.playing == true;
    _localProgressMs = progress;
    if (fetch) {
      unawaited(_fetchIfNeeded());
    } else if (mounted) {
      _updateActive(_effectiveProgress(progress));
    }
  }

  int _effectiveProgress(int progressMs) => progressMs + kLyricsLeadMs;

  void _onTick() {
    if (!mounted || !widget.enabled) return;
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
      if (!mounted) return;
      setState(() {
        _result = null;
        _message = null;
        _fetchKey = null;
        _loading = false;
        _activeIndex = -1;
      });
      return;
    }
    final key = '${p?.trackId ?? ''}|$title|$artist|${p?.durationMs ?? 0}';
    if (key == _fetchKey && (_result != null || _loading)) return;
    _fetchKey = key;
    if (!mounted) return;
    setState(() {
      _loading = true;
      _message = null;
      _result = null;
      _activeIndex = -1;
    });
    LyricsResult? res;
    try {
      res = await _lyrics.fetch(
        title: title,
        artist: artist,
        album: p?.album,
        durationMs: p?.durationMs,
      );
    } catch (_) {
      res = null;
    }
    if (!mounted || _fetchKey != key) return;
    setState(() {
      _loading = false;
      _result = res;
      if (res == null || res.isEmpty) {
        _message = 'Paroles introuvables pour ce titre';
      }
    });
    _updateActive(_effectiveProgress(_localProgressMs));
  }

  void _updateActive(int progressMs) {
    final res = _result;
    if (res == null || res.isEmpty) return;
    if (!res.synced) {
      if (_activeIndex != 0 && mounted) setState(() => _activeIndex = 0);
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
    if (!mounted) return;
    final jump = (_activeIndex - idx).abs() > 2;
    setState(() => _activeIndex = idx);
    _scrollActiveToCenter(idx, jump: jump);
  }

  void _scrollActiveToCenter(int idx, {required bool jump}) {
    if (_scrolling && !jump) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final target = (idx * _lineExtent)
          .clamp(0.0, _scroll.position.maxScrollExtent);
      if (jump) {
        _scroll.jumpTo(target);
        return;
      }
      _scrolling = true;
      _scroll
          .animateTo(
            target,
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
          )
          .whenComplete(() => _scrolling = false);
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
    if (_message != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            _message!,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.5),
              fontSize: widget.compact ? 14 : 16,
            ),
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
        final baseSize = widget.compact ? 16.0 : 26.0;
        final activeSize = widget.compact ? 22.0 : 36.0;
        return ListView.builder(
          controller: _scroll,
          physics: const ClampingScrollPhysics(),
          itemCount: lines.length,
          itemExtent: _lineExtent,
          padding: EdgeInsets.symmetric(vertical: pad.clamp(24.0, 2000.0)),
          itemBuilder: (context, i) {
            final active = i == _activeIndex;
            final dist = (i - _activeIndex).abs();
            final alpha = active
                ? 1.0
                : dist == 1
                    ? 0.45
                    : dist == 2
                        ? 0.22
                        : 0.12;
            return Align(
              alignment: Alignment.center,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  lines[i].text,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: SalonTheme.displayFont,
                    fontSize: active ? activeSize : baseSize,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w300,
                    height: 1.2,
                    color: Colors.white.withValues(alpha: alpha),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _FsArtFallback extends StatelessWidget {
  const _FsArtFallback();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.white10,
      child: Icon(Icons.album_rounded, color: Colors.white.withValues(alpha: 0.35)),
    );
  }
}

class _FsProgress extends StatelessWidget {
  const _FsProgress({
    required this.ratio,
    this.progressMs,
    this.durationMs,
  });

  final double ratio;
  final int? progressMs;
  final int? durationMs;

  String _fmt(int? ms) {
    if (ms == null || ms < 0) return '0:00';
    final s = ms ~/ 1000;
    final m = s ~/ 60;
    final r = s % 60;
    return '$m:${r.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          _fmt(progressMs),
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.45),
            fontSize: 11,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: ratio.clamp(0.0, 1.0),
              minHeight: 3,
              backgroundColor: Colors.white12,
              color: Colors.white70,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          _fmt(durationMs),
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.45),
            fontSize: 11,
          ),
        ),
      ],
    );
  }
}

class _FsBtn extends StatelessWidget {
  const _FsBtn({
    required this.icon,
    this.onTap,
    this.emphasize = false,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final size = emphasize ? 56.0 : 44.0;
    return Material(
      color: emphasize
          ? Colors.white.withValues(alpha: enabled ? 0.95 : 0.2)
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
            color: emphasize
                ? (enabled ? Colors.black87 : Colors.white24)
                : (enabled ? Colors.white : Colors.white24),
          ),
        ),
      ),
    );
  }
}
