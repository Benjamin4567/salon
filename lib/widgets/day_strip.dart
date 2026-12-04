import 'package:flutter/material.dart';

import '../models.dart';
import '../services/weather_service.dart';
import '../theme.dart';
import 'chrome.dart';

/// Bandeau sticky : départ / tip habit + présence (sans prochain RDV).
class DayStrip extends StatelessWidget {
  const DayStrip({
    super.key,
    this.weather,
    this.leaveAt,
    this.presencePlace,
    this.presenceMode,
    this.presenceUpdatedAt,
  });

  final WeatherSnapshot? weather;
  final String? leaveAt;
  final String? presencePlace;
  final String? presenceMode;
  final String? presenceUpdatedAt;

  @override
  Widget build(BuildContext context) {
    final tip = WeatherLabels.clothingTip(weather);
    final place = (presencePlace ?? '').trim();
    final leave = (leaveAt ?? '').trim();
    final String headline;
    if (leave.isNotEmpty && tip.isNotEmpty) {
      headline = 'Pars à $leave · $tip';
    } else if (leave.isNotEmpty) {
      headline = 'Pars à $leave';
    } else if (tip.isNotEmpty) {
      headline = tip;
    } else {
      headline = 'Journée calme';
    }

    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            flex: place.isNotEmpty ? 5 : 1,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'AUJOURD’HUI',
                  style: TextStyle(
                    fontFamily: SalonTheme.uiFont,
                    fontSize: 10,
                    letterSpacing: 2.0,
                    color: SalonTheme.sandDim,
                    fontWeight: FontWeight.w600,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  headline,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: SalonTheme.uiFont,
                    fontSize: 14,
                    color: tip.isEmpty && leave.isEmpty
                        ? SalonTheme.muted
                        : SalonTheme.text,
                    fontWeight: FontWeight.w500,
                    fontStyle: tip.isEmpty && leave.isEmpty
                        ? FontStyle.italic
                        : FontStyle.normal,
                    height: 1.15,
                  ),
                ),
              ],
            ),
          ),
          if (place.isNotEmpty) ...[
            const Hairline(height: 34),
            const SizedBox(width: 14),
            Expanded(
              flex: 3,
              child: PresenceBadge(
                place: place,
                mode: presenceMode ?? 'live',
                updatedAt: presenceUpdatedAt,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class PresenceBadge extends StatelessWidget {
  const PresenceBadge({
    super.key,
    required this.place,
    required this.mode,
    this.updatedAt,
  });

  final String place;
  final String mode;
  final String? updatedAt;

  @override
  Widget build(BuildContext context) {
    final m = mode.toLowerCase();
    final Color color;
    final String tag;
    if (m == 'disabled') {
      color = SalonTheme.muted;
      tag = 'bloqué';
    } else if (m == 'fake') {
      color = SalonTheme.sand;
      tag = 'fictive';
    } else {
      color = SalonTheme.on;
      tag = 'live';
    }

    String? ago;
    final raw = (updatedAt ?? '').trim();
    if (raw.isNotEmpty) {
      final t = DateTime.tryParse(raw);
      if (t != null) {
        final mins = DateTime.now().difference(t.toLocal()).inMinutes;
        if (mins < 2) {
          ago = 'à l’instant';
        } else if (mins < 60) {
          ago = 'il y a $mins min';
        } else {
          ago = 'il y a ${mins ~/ 60} h';
        }
      }
    }

    final placeLine = ago == null ? place : '$place · $ago';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: color.withValues(alpha: 0.45),
                    blurRadius: 8,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 7),
            Text(
              tag.toUpperCase(),
              style: TextStyle(
                fontFamily: SalonTheme.uiFont,
                fontSize: 10,
                letterSpacing: 1.6,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          placeLine,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontFamily: SalonTheme.uiFont,
            fontSize: 13,
            color: SalonTheme.text,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
