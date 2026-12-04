import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme.dart';
import 'dash_pages.dart';
import 'photo_backdrop.dart';

/// Rail gauche — navigation entre pages.
class DashSideRail extends StatelessWidget {
  const DashSideRail({
    super.key,
    required this.page,
    required this.onSelect,
    required this.onSettings,
    required this.onRest,
  });

  final DashPage page;
  final ValueChanged<DashPage> onSelect;
  final VoidCallback onSettings;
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
                icon: Icons.checklist_rounded,
                selected: page == DashPage.notes,
                onTap: () => onSelect(DashPage.notes),
              ),
              _RailIcon(
                icon: Icons.wb_cloudy_rounded,
                selected: page == DashPage.weather,
                onTap: () => onSelect(DashPage.weather),
              ),
              _RailIcon(
                icon: Icons.show_chart_rounded,
                selected: page == DashPage.climate,
                onTap: () => onSelect(DashPage.climate),
              ),
              _RailIcon(
                icon: Icons.music_note_rounded,
                selected: page == DashPage.music,
                onTap: () => onSelect(DashPage.music),
              ),
              _RailIcon(
                icon: Icons.sports_soccer_rounded,
                selected: page == DashPage.lausanne,
                onTap: () => onSelect(DashPage.lausanne),
              ),
              _RailIcon(
                icon: Icons.hub_rounded,
                selected: page == DashPage.zigbee,
                onTap: () => onSelect(DashPage.zigbee),
              ),
              const Spacer(),
              _RailIcon(
                icon: Icons.nightlight_round,
                onTap: onRest,
              ),
              _RailIcon(
                icon: Icons.settings_rounded,
                onTap: onSettings,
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

/// En-tête SALON + veille + réglages.
class DashHeader extends StatelessWidget {
  const DashHeader({
    super.key,
    required this.place,
    required this.onRest,
    required this.onSettings,
    this.pageTitle,
  });

  final String place;
  final VoidCallback onRest;
  final VoidCallback onSettings;
  final String? pageTitle;

  @override
  Widget build(BuildContext context) {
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
          pageTitle ?? place,
          style: TextStyle(
            fontFamily: SalonTheme.uiFont,
            color: Colors.white.withValues(alpha: 0.45),
            fontSize: 13,
          ),
        ),
        const Spacer(),
        _HeaderChip(
          icon: Icons.nightlight_round,
          label: 'En veille',
          onTap: onRest,
        ),
        const SizedBox(width: 8),
        Material(
          color: Colors.black.withValues(alpha: 0.35),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onSettings,
            child: const SizedBox(
              width: 40,
              height: 40,
              child: Icon(Icons.settings_rounded, color: Colors.white70, size: 20),
            ),
          ),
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
