import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import '../services/nest_music_service.dart';
import '../services/photo_library.dart';
import '../services/weather_service.dart';
import '../theme.dart';
import '../widgets/photo_backdrop.dart';

/// Écran de veille type cadre numérique (Frameo) : slideshow + horloge/météo.
/// Swipe L/R manuel, pinch-zoom, tap → sortir ; l’auto reprend après pause.
class RestFrameoScreen extends StatefulWidget {
  const RestFrameoScreen({
    super.key,
    required this.now,
    required this.dimmed,
    this.blackout = false,
    this.weather,
    this.roomTemp,
    this.roomHumidity,
    this.nextEvent,
    this.upcomingEvents = const [],
    this.todayEvents = const [],
    this.todayEventCount = 0,
    this.todayMatch,
    this.nextMatch,
    this.dayContext = 'off',
    this.presencePlace,
    this.playback,
    this.leaveAt,
    this.leaveHomeLabel,
    this.partyGuestCount,
    this.partyTitle,
    this.showClimate = true,
    this.showWeather = true,
    this.showNextEvent = true,
    this.slideSeconds = 10,
    this.shuffle = false,
    this.showClock = true,
    this.crossfadeMs = 900,
    this.onExit,
  });

  final DateTime now;
  final bool dimmed;
  final bool blackout;
  final WeatherSnapshot? weather;
  final double? roomTemp;
  final double? roomHumidity;
  final CalendarEvent? nextEvent;
  final List<CalendarEvent> upcomingEvents;
  final List<CalendarEvent> todayEvents;
  final int todayEventCount;
  final LsMatch? todayMatch;
  final LsMatch? nextMatch;
  final String dayContext;
  final String? presencePlace;
  final NestPlayback? playback;
  final String? leaveAt;
  final String? leaveHomeLabel;
  final int? partyGuestCount;
  final String? partyTitle;
  final bool showClimate;
  final bool showWeather;
  final bool showNextEvent;
  final int slideSeconds;
  final bool shuffle;
  final bool showClock;
  final int crossfadeMs;

  /// Un tap → retour au tableau principal.
  final VoidCallback? onExit;

  @override
  State<RestFrameoScreen> createState() => _RestFrameoScreenState();
}

class _RestFrameoScreenState extends State<RestFrameoScreen> {
  static const _resumeAfter = Duration(seconds: 8);

  List<File> _photos = const [];
  int _index = 0;
  Timer? _slideTimer;
  Timer? _reloadTimer;
  Timer? _resumeTimer;
  final _rng = math.Random();
  late final PageController _pageController;
  final _transform = TransformationController();
  bool _zoomed = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _load();
    _reloadTimer = Timer.periodic(const Duration(minutes: 2), (_) => _load());
  }

  @override
  void didUpdateWidget(covariant RestFrameoScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.slideSeconds != widget.slideSeconds ||
        oldWidget.shuffle != widget.shuffle) {
      if (!_manualPaused) _armSlide();
      if (oldWidget.shuffle != widget.shuffle) {
        unawaited(_load());
      }
    }
  }

  bool get _manualPaused => _resumeTimer?.isActive == true;

  @override
  void dispose() {
    _slideTimer?.cancel();
    _reloadTimer?.cancel();
    _resumeTimer?.cancel();
    _pageController.dispose();
    _transform.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final files = await PhotoLibrary.listImages();
    if (!mounted) return;
    final ordered = List<File>.from(files);
    if (widget.shuffle && ordered.length > 1) {
      ordered.shuffle(_rng);
    }
    final prevPath =
        _photos.isEmpty ? null : _photos[_index.clamp(0, _photos.length - 1)].path;
    var nextIndex = 0;
    if (prevPath != null && ordered.isNotEmpty) {
      final found = ordered.indexWhere((f) => f.path == prevPath);
      nextIndex = found >= 0 ? found : (_index % ordered.length);
    }
    setState(() {
      _photos = ordered;
      _index = ordered.isEmpty ? 0 : nextIndex;
    });
    if (_pageController.hasClients && ordered.isNotEmpty) {
      final page = _pageController.page?.round() ?? _index;
      if (page != _index) {
        _pageController.jumpToPage(_index);
      }
    }
    if (!_manualPaused) _armSlide();
  }

  void _armSlide() {
    _slideTimer?.cancel();
    if (_photos.length < 2 || _zoomed) return;
    final secs = widget.slideSeconds.clamp(3, 120);
    _slideTimer = Timer.periodic(Duration(seconds: secs), (_) {
      if (!mounted || _photos.length < 2 || _zoomed) return;
      final next = (_index + 1) % _photos.length;
      if (_pageController.hasClients) {
        _pageController.animateToPage(
          next,
          duration: Duration(milliseconds: widget.crossfadeMs.clamp(200, 900)),
          curve: Curves.easeInOut,
        );
      } else {
        setState(() => _index = next);
      }
    });
  }

  void _pauseAutoAndScheduleResume() {
    _slideTimer?.cancel();
    _resumeTimer?.cancel();
    _resumeTimer = Timer(_resumeAfter, () {
      if (!mounted) return;
      // Reprend le diaporama ; zoom remis à zéro
      if (_zoomed) {
        _transform.value = Matrix4.identity();
        setState(() => _zoomed = false);
      }
      _armSlide();
    });
  }

  void _onPageChanged(int i) {
    _transform.value = Matrix4.identity();
    setState(() {
      _index = i;
      _zoomed = false;
    });
    _pauseAutoAndScheduleResume();
  }

  void _onInteraction() {
    final scale = _transform.value.getMaxScaleOnAxis();
    final zoomed = scale > 1.05;
    if (zoomed != _zoomed) {
      setState(() => _zoomed = zoomed);
    }
    _pauseAutoAndScheduleResume();
    if (zoomed) {
      _slideTimer?.cancel();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.blackout) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: SizedBox.expand(),
      );
    }

    final showWeatherHud = widget.showWeather && widget.showClock;
    final w = showWeatherHud ? widget.weather : null;
    final time = DateFormat('HH:mm').format(widget.now);
    final tempLabel = w == null ? null : '${w.temperature.round()}°';
    final opacity = widget.dimmed ? 0.72 : 1.0;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Opacity(
        opacity: opacity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                // Tap simple → écran principal (sauf si zoomé : double usage
                // = d’abord dézoomer serait trop opaque ; on sort toujours).
                widget.onExit?.call();
              },
              child: _photos.isEmpty
                  ? const _FrameoFallback()
                  : PageView.builder(
                      controller: _pageController,
                      physics: _zoomed
                          ? const NeverScrollableScrollPhysics()
                          : const BouncingScrollPhysics(),
                      onPageChanged: _onPageChanged,
                      itemCount: _photos.length,
                      itemBuilder: (context, i) {
                        return InteractiveViewer(
                          transformationController: _transform,
                          minScale: 1,
                          maxScale: 4.5,
                          panEnabled: _zoomed,
                          scaleEnabled: true,
                          clipBehavior: Clip.hardEdge,
                          onInteractionStart: (_) => _onInteraction(),
                          onInteractionUpdate: (_) => _onInteraction(),
                          onInteractionEnd: (_) => _onInteraction(),
                          child: _FrameoSlide(
                            key: ValueKey(_photos[i].path),
                            file: _photos[i],
                          ),
                        );
                      },
                    ),
            ),
            if (widget.showClock) ...[
              const IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.center,
                      colors: [
                        Color(0x66000000),
                        Color(0x00000000),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 28,
                right: 32,
                child: IgnorePointer(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        time,
                        style: TextStyle(
                          fontFamily: SalonTheme.displayFont,
                          fontFamilyFallback: SalonTheme.fontFallbacks,
                          color: Colors.white.withValues(alpha: 0.95),
                          fontSize: 78,
                          fontWeight: FontWeight.w300,
                          height: 1.0,
                          letterSpacing: -1.6,
                          shadows: const [
                            Shadow(
                              blurRadius: 14,
                              color: Color(0x88000000),
                            ),
                          ],
                        ),
                      ),
                      if (tempLabel != null) ...[
                        const SizedBox(height: 8),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              WeatherLabels.icon(w!.code),
                              color: Colors.white.withValues(alpha: 0.92),
                              size: 30,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              tempLabel,
                              style: TextStyle(
                                fontFamily: SalonTheme.uiFont,
                                fontFamilyFallback: SalonTheme.fontFallbacks,
                                color: Colors.white.withValues(alpha: 0.92),
                                fontSize: 30,
                                fontWeight: FontWeight.w500,
                                shadows: const [
                                  Shadow(
                                    blurRadius: 10,
                                    color: Color(0x88000000),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Slide Frameo : photo nette centrée + fond flou aux couleurs de l’image.
class _FrameoSlide extends StatelessWidget {
  const _FrameoSlide({super.key, required this.file});

  final File file;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ClipRect(
          child: ImageFiltered(
            imageFilter: ui.ImageFilter.blur(sigmaX: 42, sigmaY: 42),
            child: Transform.scale(
              scale: 1.12,
              child: Image.file(
                file,
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
                errorBuilder: (_, __, ___) => const ColoredBox(
                  color: Color(0xFF1A120E),
                ),
              ),
            ),
          ),
        ),
        const ColoredBox(color: Color(0x33000000)),
        Image.file(
          file,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
        ),
      ],
    );
  }
}

class _FrameoFallback extends StatelessWidget {
  const _FrameoFallback({super.key});

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ClipRect(
          child: ImageFiltered(
            imageFilter: ui.ImageFilter.blur(sigmaX: 36, sigmaY: 36),
            child: Transform.scale(
              scale: 1.1,
              child: Image.asset(
                PhotoBackdrop.bundledWallpaper,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const ColoredBox(
                  color: Color(0xFF1A120E),
                ),
              ),
            ),
          ),
        ),
        const ColoredBox(color: Color(0x33000000)),
        Image.asset(
          PhotoBackdrop.bundledWallpaper,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
        ),
      ],
    );
  }
}
