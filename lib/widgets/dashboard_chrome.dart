import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import '../theme.dart';
import 'dash_pages.dart';
import 'photo_backdrop.dart';
import 'printer_3d_icon.dart';

/// Rail gauche — navigation entre pages (ordre / on-off = portail).
class DashSideRail extends StatelessWidget {
  const DashSideRail({
    super.key,
    required this.page,
    required this.onSelect,
    required this.onRest,
    this.menuPages = AppConfig.defaultMenuPages,
  });

  final DashPage page;
  final ValueChanged<DashPage> onSelect;
  final VoidCallback onRest;
  final List<MenuPageEntry> menuPages;

  static IconData iconFor(String id) => switch (id) {
        'home' => Icons.home_rounded,
        'agenda' => Icons.calendar_month_rounded,
        'weather' => Icons.wb_cloudy_rounded,
        'music' => Icons.music_note_rounded,
        'sports' => Icons.emoji_events_rounded,
        'nala' => Icons.pets_rounded,
        'announce' => Icons.campaign_rounded,
        'services' => Icons.monitor_heart_rounded,
        'printer' => Icons.print_rounded,
        _ => Icons.circle_outlined,
      };

  static DashPage? pageFor(String id) => switch (id) {
        'home' => DashPage.home,
        'agenda' => DashPage.agenda,
        'weather' => DashPage.weather,
        'music' => DashPage.music,
        'sports' => DashPage.sports,
        'nala' => DashPage.nala,
        'announce' => DashPage.announce,
        'services' => DashPage.services,
        'printer' => DashPage.printer,
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final entries = <(MenuPageEntry, DashPage)>[];
    for (final p in menuPages) {
      if (!p.enabled && p.id != 'home') continue;
      final dp = pageFor(p.id);
      if (dp != null) entries.add((p, dp));
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          width: 72,
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xBB10151E),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          ),
          child: Column(
            children: [
              for (final e in entries)
                _RailIcon(
                  icon: iconFor(e.$1.id),
                  glyph: e.$1.id == 'printer'
                      ? Printer3dIcon(
                          color: page == e.$2
                              ? const Color(0xFFB3D0FF)
                              : Colors.white.withValues(alpha: 0.75),
                        )
                      : null,
                  selected: page == e.$2,
                  onTap: () => onSelect(e.$2),
                ),
              const Spacer(),
              _RailIcon(
                icon: Icons.nightlight_round,
                onTap: onRest,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RailIcon extends StatelessWidget {
  const _RailIcon({
    required this.icon,
    this.glyph,
    this.selected = false,
    this.onTap,
  });

  final IconData icon;
  final Widget? glyph;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Material(
        color: selected
            ? const Color(0xFF6EA8FF).withValues(alpha: 0.22)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            width: 52,
            height: 52,
            child: Center(
              child: glyph ??
                  Icon(
                    icon,
                    size: 26,
                    color: selected
                        ? const Color(0xFFB3D0FF)
                        : Colors.white.withValues(alpha: 0.75),
                  ),
            ),
          ),
        ),
      ),
    );
  }
}

/// En-tête SALON + lieu + horloge (toutes pages).
/// Veille = icône lune en bas du rail (pas de doublon ici).
class DashHeader extends StatefulWidget {
  const DashHeader({
    super.key,
    required this.place,
    required this.now,
    this.pageTitle,
    this.showSeconds = true,
  });

  final String place;
  final DateTime now;
  final String? pageTitle;
  final bool showSeconds;

  @override
  State<DashHeader> createState() => _DashHeaderState();
}

class _DashHeaderState extends State<DashHeader> {
  late DateTime _now;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _now = widget.now;
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _now = DateTime.now());
    });
  }

  @override
  void didUpdateWidget(covariant DashHeader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.now != widget.now) {
      _now = widget.now;
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final time = widget.showSeconds
        ? DateFormat('HH:mm:ss').format(_now)
        : DateFormat('HH:mm').format(_now);
    final date = DateFormat('EEEE d MMMM', 'fr_FR').format(_now);
    final page = (widget.pageTitle ?? '').trim();
    final showPage = page.isNotEmpty &&
        page.toLowerCase() != widget.place.toLowerCase();

    return Row(
      children: [
        Icon(
          Icons.location_on_outlined,
          size: 18,
          color: Colors.white.withValues(alpha: 0.75),
        ),
        const SizedBox(width: 6),
        const Text(
          'SALON',
          style: TextStyle(
            fontFamily: SalonTheme.displayFont,
            fontFamilyFallback: SalonTheme.fontFallbacks,
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.w400,
            letterSpacing: 1.4,
          ),
        ),
        const SizedBox(width: 10),
        Text(
          widget.place,
          style: TextStyle(
            fontFamily: SalonTheme.uiFont,
            color: Colors.white.withValues(alpha: 0.55),
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(width: 14),
        Text(
          time,
          style: const TextStyle(
            fontFamily: SalonTheme.displayFont,
            fontFamilyFallback: SalonTheme.fontFallbacks,
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.w300,
            letterSpacing: 0.6,
            height: 1,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            date,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: SalonTheme.uiFont,
              color: Colors.white.withValues(alpha: 0.45),
              fontSize: 13,
            ),
          ),
        ),
        if (showPage) ...[
          const SizedBox(width: 12),
          Text(
            '· $page',
            style: TextStyle(
              fontFamily: SalonTheme.uiFont,
              color: Colors.white.withValues(alpha: 0.35),
              fontSize: 13,
            ),
          ),
        ],
      ],
    );
  }
}

/// Petite carte photo + citation (bas droite).
class VibeCard extends StatelessWidget {
  const VibeCard({super.key});

  static const _quotes = [
    'Good vibes, better days.',
    'Chaque petit pas compte.',
    'Respire. Tout va bien.',
  ];

  @override
  Widget build(BuildContext context) {
    final scope = PhotoScope.maybeOf(context);
    final photo = scope?.photo;
    final asset = scope?.assetFallback ?? PhotoBackdrop.bundledWallpaper;
    final quote = _quotes[DateTime.now().day % _quotes.length];

    return ClipRRect(
      borderRadius: SalonTheme.radiusLg,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            asset,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) =>
                const ColoredBox(color: Color(0xFF1A1510)),
          ),
          if (photo != null)
            Image.file(
              photo,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.15),
                  Colors.black.withValues(alpha: 0.72),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Align(
              alignment: Alignment.bottomLeft,
              child: Text(
                quote,
                style: TextStyle(
                  fontFamily: SalonTheme.uiFont,
                  fontFamilyFallback: SalonTheme.fontFallbacks,
                  color: Colors.white.withValues(alpha: 0.92),
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  height: 1.25,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
