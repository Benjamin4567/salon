import 'package:flutter/material.dart';

import '../services/roomba_status.dart';
import '../theme.dart';
import 'chrome.dart';
import 'roomba_detail_sheet.dart';

/// Bandeau compact batterie + bac Roomba (colonne gauche accueil).
class RoombaStrip extends StatelessWidget {
  const RoombaStrip({super.key, required this.status});

  final RoombaStatus status;

  @override
  Widget build(BuildContext context) {
    final bat = status.batteryPercent;
    final Color batColor;
    if (bat == null) {
      batColor = SalonTheme.muted;
    } else if (bat <= 15) {
      batColor = SalonTheme.danger;
    } else if (bat <= 35) {
      batColor = const Color(0xFFE8B86D);
    } else {
      batColor = const Color(0xFF7DCEA0);
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => showRoombaDetailSheet(context, status: status),
        child: GlassCard(
          glow: false,
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: Row(
            children: [
              const Icon(
                Icons.cleaning_services_outlined,
                color: SalonTheme.sand,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      status.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: SalonTheme.sandDim,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      status.stateLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: SalonTheme.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (status.charging) ...[
                const Icon(
                  Icons.bolt_rounded,
                  color: Color(0xFFE8B86D),
                  size: 18,
                ),
                const SizedBox(width: 6),
              ],
              if (bat != null) ...[
                Icon(Icons.battery_std_rounded, color: batColor, size: 18),
                const SizedBox(width: 4),
                Text(
                  '$bat %',
                  style: TextStyle(
                    color: batColor,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 12),
              ],
              _BinChip(full: status.binFull),
              const SizedBox(width: 4),
              const Icon(
                Icons.chevron_right_rounded,
                color: SalonTheme.muted,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BinChip extends StatelessWidget {
  const _BinChip({required this.full});

  final bool full;

  @override
  Widget build(BuildContext context) {
    final color = full ? SalonTheme.danger : const Color(0xFF7DCEA0);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            full ? Icons.delete_forever_outlined : Icons.delete_outline,
            color: color,
            size: 15,
          ),
          const SizedBox(width: 4),
          Text(
            full ? 'Bac plein' : 'Bac OK',
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
