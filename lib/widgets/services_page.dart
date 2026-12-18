import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../services/ha_lan_devices.dart';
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
    this.printer,
    this.router,
  });

  final List<ServiceProbeResult> statuses;
  final VoidCallback? onRefresh;
  final bool refreshing;
  final HaPrinterStatus? printer;
  final HaRouterStatus? router;

  @override
  Widget build(BuildContext context) {
    final down = statuses.where((s) => !s.effectiveUp).toList();
    final okCount = statuses.length - down.length;
    final hasHa = printer != null || router != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _HeaderBar(
          down: down,
          okCount: okCount,
          total: statuses.length,
          refreshing: refreshing,
          onRefresh: onRefresh,
        ),
        if (hasHa) ...[
          const SizedBox(height: 12),
          SizedBox(
            height: 148,
            child: Row(
              children: [
                if (printer != null)
                  Expanded(child: _PrinterCard(printer: printer!)),
                if (printer != null && router != null) const SizedBox(width: 12),
                if (router != null)
                  Expanded(child: _RouterCard(router: router!)),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        Expanded(
          child: statuses.isEmpty && !hasHa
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
              : statuses.isEmpty
                  ? const SizedBox.shrink()
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        final wide = constraints.maxWidth >= 720;
                        final cols = wide
                            ? (statuses.length <= 2 ? 2 : 3)
                            : (statuses.length == 1 ? 1 : 2);
                        return GridView.builder(
                          padding: EdgeInsets.zero,
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: cols,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                            childAspectRatio: wide ? 1.35 : 1.15,
                          ),
                          itemCount: statuses.length,
                          itemBuilder: (context, i) =>
                              _ServiceTile(status: statuses[i]),
                        );
                      },
                    ),
        ),
      ],
    );
  }
}

class _PrinterCard extends StatelessWidget {
  const _PrinterCard({required this.printer});

  final HaPrinterStatus printer;

  Color _tonerColor(String color) {
    return switch (color.toLowerCase()) {
      'black' => const Color(0xFFE8E8E8),
      'cyan' => const Color(0xFF3EC6E0),
      'magenta' => const Color(0xFFE05AA8),
      'yellow' => const Color(0xFFE8C84A),
      _ => SalonTheme.sand,
    };
  }

  @override
  Widget build(BuildContext context) {
    final accent = printer.ok ? SalonTheme.on : SalonTheme.danger;
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xCC1A242C), Color(0xAA12181E)],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: accent.withValues(alpha: 0.28)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.print_rounded, color: accent, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      printer.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: SalonTheme.text,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  Text(
                    printer.stateLabel,
                    style: TextStyle(
                      color: accent,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              ...printer.toners.take(4).map((t) {
                final pct = (t.percent ?? 0).clamp(0, 100) / 100.0;
                final c = _tonerColor(t.color);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 52,
                        child: Text(
                          t.color,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.45),
                            fontSize: 10,
                          ),
                        ),
                      ),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: pct,
                            minHeight: 7,
                            backgroundColor:
                                Colors.white.withValues(alpha: 0.08),
                            color: c,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 34,
                        child: Text(
                          t.percent == null ? '—' : '${t.percent}%',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.7),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}

class _RouterCard extends StatelessWidget {
  const _RouterCard({required this.router});

  final HaRouterStatus router;

  @override
  Widget build(BuildContext context) {
    final accent = router.ok ? SalonTheme.on : SalonTheme.danger;
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xCC1A242C), Color(0xAA12181E)],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: accent.withValues(alpha: 0.28)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.router_rounded, color: accent, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      router.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: SalonTheme.text,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  Text(
                    router.wanConnected ? 'WAN OK' : 'WAN DOWN',
                    style: TextStyle(
                      color: accent,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                router.externalIp == null || router.externalIp == '0.0.0.0'
                    ? 'IP externe —'
                    : 'IP ${router.externalIp}',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.55),
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '↓ ${router.downloadLabel ?? '—'}   ↑ ${router.uploadLabel ?? '—'}',
                style: const TextStyle(
                  color: SalonTheme.text,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Uptime ${router.uptimeLabel ?? '—'}',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.4),
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeaderBar extends StatelessWidget {
  const _HeaderBar({
    required this.down,
    required this.okCount,
    required this.total,
    required this.refreshing,
    this.onRefresh,
  });

  final List<ServiceProbeResult> down;
  final int okCount;
  final int total;
  final bool refreshing;
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    final allOk = down.isEmpty && total > 0;
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: (allOk ? SalonTheme.on : SalonTheme.danger)
                  .withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: (allOk ? SalonTheme.on : SalonTheme.danger)
                    .withValues(alpha: 0.28),
              ),
            ),
            child: Icon(
              allOk
                  ? Icons.verified_rounded
                  : Icons.monitor_heart_rounded,
              color: allOk ? SalonTheme.on : SalonTheme.danger,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  total == 0
                      ? 'Aucun service'
                      : (allOk
                          ? 'Tous les services sont OK'
                          : (down.length == 1
                              ? '${down.first.name} est indisponible'
                              : '${down.map((s) => s.name).join(' · ')}')),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: SalonTheme.uiFont,
                    fontFamilyFallback: SalonTheme.fontFallbacks,
                    color: allOk ? SalonTheme.text : SalonTheme.danger,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  total == 0
                      ? 'Configure-les dans le portail'
                      : '$okCount OK · ${down.length} down · sonde auto',
                  style: TextStyle(
                    fontFamily: SalonTheme.uiFont,
                    color: Colors.white.withValues(alpha: 0.45),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              onTap: refreshing ? null : onRefresh,
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: 44,
                height: 44,
                child: Center(
                  child: refreshing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: SalonTheme.sand,
                          ),
                        )
                      : Icon(
                          Icons.refresh_rounded,
                          color: Colors.white.withValues(alpha: 0.8),
                          size: 22,
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

IconData serviceMonitorIcon(String key) {
  return switch (key) {
    'document_scanner' || 'scanner' || 'print' => Icons.document_scanner_rounded,
    'security' || 'shield' || 'adguard' => Icons.security_rounded,
    'dns' || 'router' => Icons.dns_rounded,
    'storage' || 'nas' => Icons.storage_rounded,
    'home' || 'home_assistant' => Icons.home_rounded,
    'cloud' => Icons.cloud_rounded,
    'computer' || 'server' => Icons.dns_rounded,
    'mail' => Icons.mail_rounded,
    _ => Icons.monitor_heart_rounded,
  };
}

class _ServiceTile extends StatelessWidget {
  const _ServiceTile({required this.status});

  final ServiceProbeResult status;

  @override
  Widget build(BuildContext context) {
    final ok = status.effectiveUp;
    final uri = Uri.tryParse(status.url);
    final host = (uri != null && uri.host.isNotEmpty) ? uri.host : status.url;
    final hostLabel =
        (uri != null && uri.hasPort) ? '$host:${uri.port}' : host;
    final checked = status.checkedAt == null
        ? '—'
        : DateFormat('HH:mm:ss').format(status.checkedAt!.toLocal());
    final desc = status.description.trim().isEmpty
        ? 'Service interne du réseau salon.'
        : status.description.trim();

    final accent = status.simulatedDown
        ? SalonTheme.sand
        : (ok ? SalonTheme.on : SalonTheme.danger);
    final badge = status.simulatedDown
        ? 'TEST'
        : (ok ? 'EN LIGNE' : 'HORS LIGNE');

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: ok
                  ? const [
                      Color(0xCC1A2A24),
                      Color(0xAA121A22),
                    ]
                  : const [
                      Color(0xCC3A1C24),
                      Color(0xAA161018),
                    ],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: accent.withValues(alpha: ok ? 0.22 : 0.4),
            ),
            boxShadow: [
              if (!ok)
                BoxShadow(
                  color: SalonTheme.danger.withValues(alpha: 0.16),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
            ],
          ),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      serviceMonitorIcon(status.icon),
                      color: accent,
                      size: 20,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: accent.withValues(alpha: 0.28),
                      ),
                    ),
                    child: Text(
                      badge,
                      style: TextStyle(
                        color: accent,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7,
                      ),
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                status.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: SalonTheme.uiFont,
                  fontFamilyFallback: SalonTheme.fontFallbacks,
                  color: SalonTheme.text,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                desc,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: SalonTheme.uiFont,
                  fontFamilyFallback: SalonTheme.fontFallbacks,
                  color: Colors.white.withValues(alpha: 0.62),
                  fontSize: 12,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                hostLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.38),
                  fontSize: 11,
                  fontFamily: SalonTheme.uiFont,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    ok ? Icons.schedule_rounded : Icons.error_outline_rounded,
                    size: 13,
                    color: ok
                        ? Colors.white.withValues(alpha: 0.35)
                        : SalonTheme.danger.withValues(alpha: 0.9),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      ok
                          ? 'Vu $checked${status.latencyMs != null ? ' · ${status.latencyMs} ms' : ''}'
                          : (status.error ?? 'Injoignable'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: ok
                            ? Colors.white.withValues(alpha: 0.45)
                            : SalonTheme.danger.withValues(alpha: 0.9),
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
