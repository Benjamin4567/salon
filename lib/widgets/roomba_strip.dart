import 'package:flutter/material.dart';

import '../services/roomba_status.dart';
import '../theme.dart';
import 'roomba_detail_sheet.dart';

/// Carte Roomba compacte (entre Lausanne et Fribourg).
class RoombaStrip extends StatelessWidget {
  const RoombaStrip({
    super.key,
    required this.status,
    this.loading = false,
  });

  final RoombaStatus status;
  final bool loading;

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
        borderRadius: BorderRadius.circular(18),
        onTap: loading
            ? null
            : () => showRoombaDetailSheet(context, status: status),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: SalonTheme.glass,
            border: Border.all(color: SalonTheme.glassBorder),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withValues(alpha: 0.10),
                Colors.white.withValues(alpha: 0.03),
                Colors.black.withValues(alpha: 0.22),
              ],
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.cleaning_services_outlined,
                      color: SalonTheme.sand,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Roomba',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: SalonTheme.sandDim,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                    if (!loading)
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: SalonTheme.muted,
                        size: 18,
                      ),
                  ],
                ),
                const Spacer(),
                if (loading)
                  const Text(
                    'Sync…',
                    style: TextStyle(
                      color: SalonTheme.muted,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                else ...[
                  Text(
                    status.stateLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: SalonTheme.text,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      if (status.charging) ...[
                        const Icon(
                          Icons.bolt_rounded,
                          color: Color(0xFFE8B86D),
                          size: 16,
                        ),
                        const SizedBox(width: 2),
                      ],
                      if (bat != null) ...[
                        Icon(Icons.battery_std_rounded,
                            color: batColor, size: 16),
                        const SizedBox(width: 3),
                        Text(
                          '$bat %',
                          style: TextStyle(
                            color: batColor,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ] else
                        const Text(
                          '—',
                          style: TextStyle(color: SalonTheme.muted),
                        ),
                      const Spacer(),
                      _BinChip(full: status.binFull),
                    ],
                  ),
                ],
              ],
            ),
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
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            full ? Icons.delete_forever_outlined : Icons.delete_outline,
            color: color,
            size: 13,
          ),
          const SizedBox(width: 3),
          Text(
            full ? 'Plein' : 'Bac OK',
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
