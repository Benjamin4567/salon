import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme.dart';
import 'chrome.dart';

class ClockPanel extends StatelessWidget {
  const ClockPanel({
    super.key,
    required this.now,
    this.showSeconds = true,
    this.compact = false,
  });

  final DateTime now;
  final bool showSeconds;

  /// Horloge un peu plus basse quand la musique occupe de la place.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final time = DateFormat('HH:mm').format(now);
    final seconds = DateFormat('ss').format(now);
    final date = DateFormat('EEEE d MMMM', 'fr_FR').format(now);
    final timeSize = compact ? 58.0 : 84.0;
    final secSize = compact ? 16.0 : 20.0;

    return GlassCard(
      glow: true,
      // Pas de clip : les glyphes fins (HH:mm) dépassent souvent height:1.0
      // et ClipRRect/BackdropFilter laissent une bande blanche au milieu.
      clipContent: false,
      padding: compact
          ? const EdgeInsets.fromLTRB(16, 16, 16, 14)
          : const EdgeInsets.fromLTRB(22, 22, 22, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Pas de FittedBox : sous contrainte largeur il écrasait HH:mm
          // et les secondes flottaient / se dédoublaient.
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: Text(
                  time,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.visible,
                  style: Theme.of(context).textTheme.displayLarge?.copyWith(
                        fontSize: timeSize,
                        letterSpacing: compact ? -2.0 : -3.2,
                        fontWeight: FontWeight.w200,
                        height: 1.05,
                        leadingDistribution: TextLeadingDistribution.even,
                        shadows: [
                          Shadow(
                            color: SalonTheme.sand.withValues(alpha: 0.12),
                            blurRadius: 28,
                          ),
                        ],
                      ),
                ),
              ),
              if (showSeconds)
                Padding(
                  padding: EdgeInsets.only(
                    left: 8,
                    bottom: compact ? 6 : 10,
                  ),
                  child: Text(
                    seconds,
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      fontFamily: SalonTheme.displayFont,
                      fontFamilyFallback: SalonTheme.fontFallbacks,
                      fontSize: secSize,
                      fontWeight: FontWeight.w300,
                      height: 1.0,
                      color: SalonTheme.sand.withValues(alpha: 0.55),
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
            ],
          ),
          SizedBox(height: compact ? 8 : 10),
          const Hairline(horizontal: true),
          SizedBox(height: compact ? 6 : 8),
          Text(
            date.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: SalonTheme.uiFont,
              fontFamilyFallback: SalonTheme.fontFallbacks,
              fontSize: compact ? 11 : 12,
              fontWeight: FontWeight.w500,
              letterSpacing: compact ? 1.8 : 2.4,
              color: SalonTheme.sandDim,
            ),
          ),
        ],
      ),
    );
  }
}
