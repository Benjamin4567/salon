import 'package:flutter/material.dart';

import '../services/roomba_status.dart';
import '../theme.dart';
import 'chrome.dart';
import 'roomba_detail_sheet.dart';

/// Carte Roomba — même verre / en-tête que Lausanne & Fribourg.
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
        borderRadius: BorderRadius.circular(22),
        onTap: loading
            ? null
            : () => showRoombaDetailSheet(context, status: status),
        child: GlassCard(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 20,
                child: Row(
                  children: [
                    Icon(
                      Icons.cleaning_services_outlined,
                      size: 16,
                      color: loading ? SalonTheme.muted : SalonTheme.sand,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'ROOMBA',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: SalonTheme.uiFont,
                          fontFamilyFallback: SalonTheme.fontFallbacks,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.8,
                          color: SalonTheme.sandDim,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: SalonTheme.muted,
                      size: 18,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: loading
                    ? const Align(
                        alignment: Alignment.topLeft,
                        child: Text(
                          'Sync…',
                          style: TextStyle(
                            color: SalonTheme.muted,
                            fontSize: 13,
                          ),
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            status.stateLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: SalonTheme.text,
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              height: 1.1,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            status.charging ? 'En charge' : 'Batterie',
                            style: const TextStyle(
                              color: SalonTheme.muted,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              if (status.charging)
                                const Padding(
                                  padding: EdgeInsets.only(right: 4),
                                  child: Icon(
                                    Icons.bolt_rounded,
                                    color: Color(0xFFE8B86D),
                                    size: 18,
                                  ),
                                ),
                              Icon(
                                Icons.battery_std_rounded,
                                color: batColor,
                                size: 18,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                bat == null ? '—' : '$bat %',
                                style: TextStyle(
                                  color: batColor,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const Spacer(),
                          _BinChip(full: status.binFull),
                        ],
                      ),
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
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(
            full ? Icons.delete_forever_outlined : Icons.delete_outline,
            color: color,
            size: 16,
          ),
          const SizedBox(width: 8),
          Text(
            full ? 'Bac plein' : 'Bac OK',
            style: TextStyle(
              color: color,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
