import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../services/service_monitor.dart';
import '../theme.dart';
import 'chrome.dart';

/// Page mural : état des services internes (LAN).
class ServicesPage extends StatelessWidget {
  const ServicesPage({
    super.key,
    required this.statuses,
    this.onRefresh,
    this.refreshing = false,
  });

  final List<ServiceProbeResult> statuses;
  final VoidCallback? onRefresh;
  final bool refreshing;

  @override
  Widget build(BuildContext context) {
    final down = statuses.where((s) => !s.effectiveUp).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                down == 0
                    ? 'Tous les services OK'
                    : '$down service${down > 1 ? 's' : ''} indisponible${down > 1 ? 's' : ''}',
                style: TextStyle(
                  fontFamily: SalonTheme.uiFont,
                  fontFamilyFallback: SalonTheme.fontFallbacks,
                  color: down == 0 ? SalonTheme.on : SalonTheme.danger,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: refreshing ? null : onRefresh,
              icon: refreshing
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Actualiser'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Expanded(
          child: statuses.isEmpty
              ? const GlassCard(
                  child: Center(
                    child: Text(
                      'Aucun service configuré.\nAjoute-en depuis le portail web.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: SalonTheme.muted,
                        fontFamily: SalonTheme.uiFont,
                        fontSize: 14,
                        height: 1.4,
                      ),
                    ),
                  ),
                )
              : GridView.builder(
                  padding: EdgeInsets.zero,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 2.4,
                  ),
                  itemCount: statuses.length,
                  itemBuilder: (context, i) => _ServiceTile(status: statuses[i]),
                ),
        ),
      ],
    );
  }
}

class _ServiceTile extends StatelessWidget {
  const _ServiceTile({required this.status});

  final ServiceProbeResult status;

  @override
  Widget build(BuildContext context) {
    final ok = status.effectiveUp;
    final host = Uri.tryParse(status.url)?.host ?? status.url;
    final checked = status.checkedAt == null
        ? '—'
        : DateFormat('HH:mm:ss').format(status.checkedAt!.toLocal());
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                ok ? Icons.check_circle_rounded : Icons.error_rounded,
                size: 18,
                color: ok ? SalonTheme.on : SalonTheme.danger,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  status.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: SalonTheme.text,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                status.simulatedDown
                    ? 'TEST'
                    : (ok ? 'OK' : 'DOWN'),
                style: TextStyle(
                  color: status.simulatedDown
                      ? SalonTheme.sand
                      : (ok ? SalonTheme.on : SalonTheme.danger),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
          const Spacer(),
          Text(
            host,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.45),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            ok
                ? 'Vu $checked${status.latencyMs != null ? ' · ${status.latencyMs} ms' : ''}'
                : '${status.error ?? 'Injoignable'} · $checked',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: ok ? SalonTheme.muted : SalonTheme.danger.withValues(alpha: 0.9),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}
