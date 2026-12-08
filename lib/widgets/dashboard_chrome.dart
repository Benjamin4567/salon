import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme.dart';
import 'dash_pages.dart';
import 'photo_backdrop.dart';

/// Rail gauche — navigation entre pages.
class DashSideRail extends StatelessWidget {
  const DashSideRail({
    super.key,
    required this.page,
    required this.onSelect,
    required this.onRest,
  });

  final DashPage page;
  final ValueChanged<DashPage> onSelect;
  final VoidCallback onRest;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          width: 56,
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: const Color(0xBB10151E),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          ),
          child: Column(
            children: [
              _RailIcon(
                icon: Icons.home_rounded,
                selected: page == DashPage.home,
                onTap: () => onSelect(DashPage.home),
              ),
              _RailIcon(
                icon: Icons.calendar_month_rounded,
                selected: page == DashPage.agenda,
                onTap: () => onSelect(DashPage.agenda),
              ),
              _RailIcon(
                icon: Icons.wb_cloudy_rounded,
                selected: page == DashPage.weather,
                onTap: () => onSelect(DashPage.weather),
              ),
              _RailIcon(
                icon: Icons.music_note_rounded,
                selected: page == DashPage.music,
                onTap: () => onSelect(DashPage.music),
              ),
              _RailIcon(
                icon: Icons.emoji_events_rounded,
                selected: page == DashPage.sports,
                onTap: () => onSelect(DashPage.sports),
              ),
              _RailIcon(
                icon: Icons.campaign_rounded,
                selected: page == DashPage.announce,
                onTap: () => onSelect(DashPage.announce),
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
    this.selected = false,
    this.onTap,
  });

  final IconData icon;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Material(
        color: selected
            ? const Color(0xFF6EA8FF).withValues(alpha: 0.22)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(
              icon,
              size: 20,
              color: selected
                  ? const Color(0xFFB3D0FF)
                  : Colors.white.withValues(alpha: 0.7),
            ),
          ),
        ),
      ),
    );
  }
}

/// En-tête SALON + lieu + horloge (toutes pages) + veille.
class DashHeader extends StatefulWidget {
  const DashHeader({
    super.key,
    required this.place,
    required this.onRest,
    required this.now,
    this.pageTitle,
    this.showSeconds = true,
  });

  final String place;
  final VoidCallback onRest;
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
        const Spacer(),
        _HeaderChip(
          icon: Icons.nightlight_round,
          label: 'En veille',
          onTap: widget.onRest,
        ),
      ],
    );
  }
}

class _HeaderChip extends StatelessWidget {
  const _HeaderChip({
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
      color: Colors.black.withValues(alpha: 0.35),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: Colors.white.withValues(alpha: 0.9)),
              const SizedBox(width: 7),
              Text(
                label,
                style: const TextStyle(
                  fontFamily: SalonTheme.uiFont,
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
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
