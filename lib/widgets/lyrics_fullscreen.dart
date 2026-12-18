import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../services/lyrics_service.dart';
import '../services/nest_music_service.dart';
import '../theme.dart';

/// Légère avance vs progress Spotify (souvent en retard sur Nest / poll).
/// Sûr tant qu’on ne ré-ancre JAMAIS en arrière sur du simple lag.
const int kLyricsLeadMs = 350;

/// Plein écran paroles (style Spotify) — contrôles en bas, pas de veille côté dashboard.
class LyricsFullscreen extends StatefulWidget {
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
    this.onSeek,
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
  final ValueChanged<int>? onSeek;

  @override
  State<LyricsFullscreen> createState() => _LyricsFullscreenState();
}

class _LyricsFullscreenState extends State<LyricsFullscreen> {
  double? _dragProgress;
  double? _dragVolume;
  double? _heldVolume;
  DateTime? _volumeHoldUntil;

  /// Progression lissée (évite les sauts du poll Spotify).
  int _localProgressMs = 0;
  int _anchorProgressMs = 0;
  DateTime? _progressAnchorAt;
  bool _progressPlaying = false;
  String? _progressTrackKey;
  Timer? _progressTick;

  @override
  void initState() {
    super.initState();
    _syncProgressFromPlayback(force: true);
    _progressTick = Timer.periodic(
      const Duration(milliseconds: 200),
      (_) => _onProgressTick(),
    );
  }

  @override
  void didUpdateWidget(covariant LyricsFullscreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncProgressFromPlayback(force: false);
    _maybeReleaseVolumeHold();
  }

  @override
  void dispose() {
    _progressTick?.cancel();
    super.dispose();
  }

  String _trackKey(NestPlayback? p) =>
      '${p?.trackId ?? ''}|${p?.title ?? ''}|${p?.artist ?? ''}';

  void _syncProgressFromPlayback({required bool force}) {
    final p = widget.playback;
    final key = _trackKey(p);
    final server = p?.progressMs ?? 0;
    final playing = p?.playing == true;
    final trackChanged = key != _progressTrackKey;
    if (force || trackChanged) {
      _progressTrackKey = key;
      _reanchorProgress(server, playing);
      return;
    }
    if (playing != _progressPlaying) {
      if (!playing) {
        // Pause : fige la barre, n’adopte pas un progress Spotify en retard.
        _progressPlaying = false;
        _anchorProgressMs = _localProgressMs;
        _progressAnchorAt = DateTime.now();
      } else {
        _reanchorProgress(server, true);
      }
      return;
    }
    final delta = server - _localProgressMs;
    // Avant seulement, ou gros seek arrière (utilisateur).
    if (delta > 1500 || delta < -4000) {
      _reanchorProgress(server, playing);
    }
  }

  void _reanchorProgress(int serverMs, bool playing) {
    _anchorProgressMs = serverMs;
    _progressAnchorAt = DateTime.now();
    _progressPlaying = playing;
    _localProgressMs = serverMs;
  }

  void _onProgressTick() {
    if (!mounted || _dragProgress != null) return;
    final p = widget.playback;
    final dur = p?.durationMs;
    if (_progressPlaying && _progressAnchorAt != null) {
      final elapsed =
          DateTime.now().difference(_progressAnchorAt!).inMilliseconds;
      var next = _anchorProgressMs + elapsed;
      if (dur != null && dur > 0) next = next.clamp(0, dur);
      if (next < _localProgressMs) next = _localProgressMs;
      if (next == _localProgressMs) return;
      setState(() => _localProgressMs = next);
    }
  }

  void _maybeReleaseVolumeHold() {
    // Ne jamais lâcher le volume local tant que Spotify n’a pas rattrapé.
    // (Avant : un timeout renvoyait le curseur à l’ancienne valeur.)
    final held = _heldVolume;
    if (held == null) return;
    final server = widget.playback?.volume;
    if (server != null && (server - held).abs() < 0.03) {
      _heldVolume = null;
      _volumeHoldUntil = null;
    }
  }

  double get _displayVolume {
    if (_dragVolume != null) return _dragVolume!.clamp(0.0, 1.0);
    if (_heldVolume != null) return _heldVolume!.clamp(0.0, 1.0);
    return (widget.playback?.volume ?? 0.5).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.playback;
    final hasTrack = p?.hasTrack == true;
    final vol = _displayVolume;
    final art = p?.albumArtUrl;
    final duration = p?.durationMs ?? 0;
    final progressMs = _localProgressMs;
    final ratio = _dragProgress ??
        (duration > 0 ? (progressMs / duration).clamp(0.0, 1.0) : 0.0);
    final displayMs = duration > 0 ? (ratio * duration).round() : progressMs;

    return Material(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          _LyricsBlurredArt(artUrl: art),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xCC000000),
                  Color(0x99000000),
                  Color(0xE6000000),
                ],
                stops: [0.0, 0.45, 1.0],
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: widget.onClose,
                        icon: const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 32,
                        ),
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
                    playback: widget.playback,
                    compact: false,
                    enabled: true,
                    onSeekLine: widget.onSeek == null
                        ? null
                        : (ms) {
                            setState(() => _dragProgress = null);
                            widget.onSeek!(ms);
                          },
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
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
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
                        ],
                      ),
                      const SizedBox(height: 6),
                      _FsSeekBar(
                        ratio: ratio,
                        progressMs: displayMs,
                        durationMs: duration > 0 ? duration : null,
                        enabled: hasTrack &&
                            widget.onSeek != null &&
                            duration > 0 &&
                            !widget.busy,
                        onChanged: (v) => setState(() => _dragProgress = v),
                        onCommit: (v) {
                          final ms = (v * duration).round();
                          setState(() {
                            _dragProgress = null;
                            _reanchorProgress(ms, p?.playing == true);
                          });
                          widget.onSeek?.call(ms);
                        },
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          _FsBtn(
                            icon: Icons.skip_previous_rounded,
                            onTap: hasTrack ? widget.onPrevious : null,
                          ),
                          const SizedBox(width: 8),
                          _FsBtn(
                            icon: p?.playing == true
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            onTap: hasTrack ? widget.onPlayPause : null,
                            emphasize: true,
                          ),
                          const SizedBox(width: 8),
                          _FsBtn(
                            icon: Icons.skip_next_rounded,
                            onTap: hasTrack ? widget.onNext : null,
                          ),
                          if (widget.onStop != null) ...[
                            const SizedBox(width: 8),
                            _FsBtn(
                              icon: Icons.stop_rounded,
                              onTap: hasTrack ? widget.onStop : null,
                            ),
                          ],
                          const Spacer(),
                          if (widget.onVolumeChanged != null &&
                              widget.onVolumeCommit != null) ...[
                            Icon(
                              Icons.volume_up_rounded,
                              size: 22,
                              color: Colors.white.withValues(alpha: 0.55),
                            ),
                            SizedBox(
                              width: 168,
                              child: SliderTheme(
                                data: SliderTheme.of(context).copyWith(
                                  trackHeight: 5,
                                  thumbShape: const RoundSliderThumbShape(
                                    enabledThumbRadius: 9,
                                  ),
                                  overlayShape: const RoundSliderOverlayShape(
                                    overlayRadius: 16,
                                  ),
                                  activeTrackColor: Colors.white70,
                                  inactiveTrackColor: Colors.white24,
                                  thumbColor: Colors.white,
                                ),
                                child: Slider(
                                  value: vol,
                                  onChanged: widget.busy
                                      ? null
                                      : (v) {
                                          setState(() {
                                            _dragVolume = v;
                                            _heldVolume = null;
                                          });
                                          widget.onVolumeChanged?.call(v);
                                        },
                                  onChangeEnd: widget.busy
                                      ? null
                                      : (v) {
                                          setState(() {
                                            _dragVolume = null;
                                            _heldVolume = v;
                                            _volumeHoldUntil = null;
                                          });
                                          widget.onVolumeCommit?.call(v);
                                        },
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
        ],
      ),
    );
  }
}

/// Cover album floutée (ImageFiltered, pas BackdropFilter — léger sur Pi).
class _LyricsBlurredArt extends StatelessWidget {
  const _LyricsBlurredArt({this.artUrl});

  final String? artUrl;

  @override
  Widget build(BuildContext context) {
    final url = (artUrl ?? '').trim();
    return ColoredBox(
      color: Colors.black,
      child: url.isEmpty
          ? const SizedBox.expand()
          : AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              switchInCurve: Curves.easeOut,
              switchOutCurve: Curves.easeIn,
              child: KeyedSubtree(
                key: ValueKey(url),
                child: ImageFiltered(
                  imageFilter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                  child: Image.network(
                    url,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    height: double.infinity,
                    gaplessPlayback: true,
                    errorBuilder: (_, __, ___) => const SizedBox.expand(),
                  ),
                ),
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
    this.onSeekLine,
  });

  final NestPlayback? playback;
  final bool compact;
  final bool enabled;
  final ValueChanged<int>? onSeekLine;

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
  int? _pendingScrollIdx;

  double get _lineExtent => widget.compact ? 52.0 : 96.0;

  @override
  void initState() {
    super.initState();
    _reanchor(fetch: true, allowBackward: true);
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
      // Nouvelle piste tout de suite : vide l’ancien texte sans attendre.
      _fetchKey = null;
      if (mounted) {
        setState(() {
          _result = null;
          _message = null;
          _loading = true;
          _activeIndex = -1;
        });
      }
      _reanchor(fetch: true, allowBackward: true);
      return;
    }

    final server = p?.progressMs ?? 0;
    final playing = p?.playing == true;
    final wasPlaying = oldP?.playing == true;

    if (playing != wasPlaying) {
      if (!playing) {
        // Pause : fige l’horloge locale (ne pas adopter le lag Spotify).
        _anchorPlaying = false;
        _anchorProgressMs = _localProgressMs;
        _anchorAt = DateTime.now();
      } else {
        // Reprise : Spotify est la référence (seek pendant pause possible).
        _applyServerProgress(server, playing: true, allowBackward: true);
      }
      return;
    }

    final delta = server - _localProgressMs;
    // HA / Cast : media_position est souvent figé → un rewind artificiel
    // recalerait les paroles en boucle. On ne suit que les avances.
    final trustRewind = (p?.controlVia ?? 'spotify') == 'spotify';
    if (delta > 1200) {
      // Local en retard → rattrapage (seek avant / drift).
      _applyServerProgress(server, playing: playing, allowBackward: false);
    } else if (trustRewind && delta < -4000) {
      // Gros saut arrière = seek utilisateur (pas du lag poll ~0.5–2 s).
      _applyServerProgress(server, playing: playing, allowBackward: true);
    }
    // Sinon : ignore le yoyo Spotify / position HA figée, horloge locale.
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
    _tick = Timer.periodic(const Duration(milliseconds: 100), (_) => _onTick());
  }

  void _reanchor({required bool fetch, bool allowBackward = false}) {
    final p = widget.playback;
    _applyServerProgress(
      p?.progressMs ?? 0,
      playing: p?.playing == true,
      allowBackward: allowBackward,
    );
    if (fetch) unawaited(_fetchIfNeeded());
  }

  /// Pose une nouvelle ancre. Si [allowBackward] est false et que le serveur
  /// est en retard, on ne recule ni l’horloge ni la ligne active (évite freeze).
  void _applyServerProgress(
    int serverMs, {
    required bool playing,
    required bool allowBackward,
  }) {
    final adopted = (!allowBackward && serverMs < _localProgressMs)
        ? _localProgressMs
        : serverMs;
    _anchorProgressMs = adopted;
    _anchorAt = DateTime.now();
    _anchorPlaying = playing;
    _localProgressMs = adopted;
    if (mounted) {
      _updateActive(
        _effectiveProgress(adopted),
        allowBackward: allowBackward,
      );
    }
  }

  int _effectiveProgress(int progressMs) => progressMs + kLyricsLeadMs;

  void _onTick() {
    if (!mounted || !widget.enabled) return;
    final p = widget.playback;
    if (p == null) return;
    if (!p.playing || !_anchorPlaying) {
      return;
    }
    final anchor = _anchorAt;
    if (anchor == null) return;
    final elapsed = DateTime.now().difference(anchor).inMilliseconds;
    var next = _anchorProgressMs + elapsed;
    final dur = p.durationMs;
    if (dur != null && dur > 0) next = next.clamp(0, dur);
    // Horloge monotone : ne jamais reculer pendant la lecture.
    if (next < _localProgressMs) next = _localProgressMs;
    if (next == _localProgressMs) return;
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
    _updateActive(
      _effectiveProgress(_localProgressMs),
      allowBackward: true,
    );
  }

  void _updateActive(int progressMs, {bool allowBackward = false}) {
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
    // Pendant la lecture : la ligne active ne recule jamais (évite le yoyo).
    if (!allowBackward && _activeIndex >= 0 && idx < _activeIndex) {
      return;
    }
    if (idx == _activeIndex) return;
    if (!mounted) return;
    final jump = (_activeIndex - idx).abs() > 2;
    setState(() => _activeIndex = idx);
    _scrollActiveToCenter(idx, jump: jump);
  }

  void _scrollActiveToCenter(int idx, {required bool jump}) {
    _pendingScrollIdx = idx;
    if (_scrolling && !jump) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final targetIdx = _pendingScrollIdx ?? idx;
      final target = (targetIdx * _lineExtent)
          .clamp(0.0, _scroll.position.maxScrollExtent);
      if (jump) {
        _scrolling = false;
        _scroll.jumpTo(target);
        return;
      }
      _scrolling = true;
      _scroll
          .animateTo(
            target,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
          )
          .whenComplete(() {
            _scrolling = false;
            final pending = _pendingScrollIdx;
            if (pending != null && pending != targetIdx && mounted) {
              _scrollActiveToCenter(pending, jump: false);
            }
          });
    });
  }

  void _tapLine(int index) {
    final res = _result;
    if (res == null || !res.synced || widget.onSeekLine == null) return;
    if (index < 0 || index >= res.lines.length) return;
    final ms = res.lines[index].timeMs;
    setState(() => _activeIndex = index);
    _scrollActiveToCenter(index, jump: true);
    // Seek exact (sans lead) pour repartir sur la phrase.
    widget.onSeekLine!(ms);
    _anchorProgressMs = ms;
    _anchorAt = DateTime.now();
    _localProgressMs = ms;
    _anchorPlaying = widget.playback?.playing == true;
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

    final canSeek = _result?.synced == true && widget.onSeekLine != null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final pad = (constraints.maxHeight / 2) - (_lineExtent / 2);
        final baseSize = widget.compact ? 15.0 : 24.0;
        final activeSize = widget.compact ? 20.0 : 32.0;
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
                    ? 0.42
                    : dist == 2
                        ? 0.22
                        : 0.12;
            return Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: canSeek ? () => _tapLine(i) : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Align(
                    alignment: Alignment.center,
                    child: AnimatedScale(
                      scale: active ? 1.04 : 1.0,
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      child: AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        style: TextStyle(
                          fontFamily: SalonTheme.displayFont,
                          fontSize: active ? activeSize : baseSize,
                          fontWeight:
                              active ? FontWeight.w600 : FontWeight.w300,
                          height: 1.25,
                          color: Colors.white.withValues(alpha: alpha),
                        ),
                        child: Text(
                          lines[i].text,
                          textAlign: TextAlign.center,
                          softWrap: true,
                          maxLines: widget.compact ? 2 : 3,
                          overflow: TextOverflow.fade,
                        ),
                      ),
                    ),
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

class _FsSeekBar extends StatelessWidget {
  const _FsSeekBar({
    required this.ratio,
    required this.progressMs,
    this.durationMs,
    required this.enabled,
    required this.onChanged,
    required this.onCommit,
  });

  final double ratio;
  final int progressMs;
  final int? durationMs;
  final bool enabled;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onCommit;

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
        SizedBox(
          width: 40,
          child: Text(
            _fmt(progressMs),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.45),
              fontSize: 12,
            ),
          ),
        ),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 4,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
              activeTrackColor: Colors.white70,
              inactiveTrackColor: Colors.white24,
              thumbColor: Colors.white,
            ),
            child: Slider(
              value: ratio.clamp(0.0, 1.0),
              onChanged: enabled ? onChanged : null,
              onChangeEnd: enabled ? onCommit : null,
            ),
          ),
        ),
        SizedBox(
          width: 40,
          child: Text(
            _fmt(durationMs),
            textAlign: TextAlign.right,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.45),
              fontSize: 12,
            ),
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
