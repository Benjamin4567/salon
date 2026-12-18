import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../services/ha_lan_devices.dart';
import '../services/roomba_status.dart';
import '../services/service_monitor.dart';
import '../theme.dart';
import 'chrome.dart';
import 'ha_device_detail_sheet.dart';
import 'roomba_detail_sheet.dart';

/// Page mural : services LAN + appareils HA (même style de carte).
class ServicesPage extends StatelessWidget {
  const ServicesPage({
    super.key,
    required this.statuses,
    this.onRefresh,
    this.refreshing = false,
    this.printer,
    this.router,
    this.roomba,
    this.roombaLoading = false,
  });

  final List<ServiceProbeResult> statuses;
  final VoidCallback? onRefresh;
  final bool refreshing;
  final HaPrinterStatus? printer;
  final HaRouterStatus? router;
  final RoombaStatus? roomba;
  final bool roombaLoading;

  @override
  Widget build(BuildContext context) {
    final down = statuses.where((s) => !s.effectiveUp).toList();
    final okCount = statuses.length - down.length;
    final cards = <Widget>[
      if (printer != null) _PrinterCard(printer: printer!),
      if (router != null) _RouterCard(router: router!),
      if (roomba != null || roombaLoading)
        _RoombaCard(
          status: roomba ??
              const RoombaStatus(name: 'Roomba', state: ''),
          loading: roombaLoading || roomba == null || !roomba!.hasData,
        ),
      for (final s in statuses) _ServiceCard(status: s),
    ];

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
        const SizedBox(height: 14),
        Expanded(
          child: cards.isEmpty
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
              : LayoutBuilder(
                  builder: (context, constraints) {
                    const gap = 12.0;
                    final cols = constraints.maxWidth >= 560 ? 2 : 1;
                    final cardW =
                        (constraints.maxWidth - gap * (cols - 1)) / cols;
                    return SingleChildScrollView(
                      padding: EdgeInsets.zero,
                      child: Wrap(
                        spacing: gap,
                        runSpacing: gap,
                        children: [
                          for (final c in cards)
                            SizedBox(width: cardW, child: c),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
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
              allOk ? Icons.verified_rounded : Icons.monitor_heart_rounded,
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
                      ? 'Services & appareils'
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
                      ? 'Canon · Synology · sondes LAN'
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

/// Carte unifiée (verre sombre + badge statut).
class _GlassDeviceCard extends StatelessWidget {
  const _GlassDeviceCard({
    required this.icon,
    required this.title,
    required this.badge,
    required this.accent,
    required this.body,
    this.onTap,
    this.footer,
  });

  final IconData icon;
  final String title;
  final String badge;
  final Color accent;
  final Widget body;
  final VoidCallback? onTap;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: ClipRRect(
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
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(icon, color: accent, size: 18),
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
                      if (onTap != null) ...[
                        const SizedBox(width: 4),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: Colors.white.withValues(alpha: 0.35),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: SalonTheme.text,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 6),
                  body,
                  if (footer != null) ...[
                    const SizedBox(height: 8),
                    footer!,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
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
    return _GlassDeviceCard(
      icon: Icons.print_rounded,
      title: printer.name,
      badge: printer.stateLabel.toUpperCase(),
      accent: accent,
      onTap: () => showHaPrinterDetailSheet(context, printer: printer),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final t in printer.toners.take(4))
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 48,
                    child: Text(
                      t.label ?? t.color,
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
                        value: ((t.percent ?? 0).clamp(0, 100)) / 100.0,
                        minHeight: 6,
                        backgroundColor: Colors.white.withValues(alpha: 0.08),
                        color: _tonerColor(t.color),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 30,
                    child: Text(
                      t.percent == null ? '—' : '${t.percent}%',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.7),
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _RoombaCard extends StatelessWidget {
  const _RoombaCard({required this.status, this.loading = false});

  final RoombaStatus status;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final bat = status.batteryPercent;
    final ok = !loading &&
        status.state.trim().toLowerCase() != 'error' &&
        status.state.trim().toLowerCase() != 'unavailable';
    final accent = loading
        ? SalonTheme.muted
        : (ok ? SalonTheme.on : SalonTheme.danger);
    final badge = loading
        ? 'SYNC…'
        : (status.binFull
            ? 'BAC PLEIN'
            : status.stateLabel.toUpperCase());
    return _GlassDeviceCard(
      icon: Icons.cleaning_services_rounded,
      title: status.name.trim().isEmpty ? 'Roomba' : status.name.trim(),
      badge: badge,
      accent: status.binFull ? SalonTheme.danger : accent,
      onTap: loading
          ? null
          : () => showRoombaDetailSheet(context, status: status),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            loading
                ? 'Synchronisation…'
                : (status.charging ? 'En charge' : status.stateLabel),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.55),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            bat == null ? 'Batterie —' : 'Batterie $bat %',
            style: const TextStyle(
              color: SalonTheme.text,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            status.binFull ? 'Bac plein' : 'Bac OK',
            style: TextStyle(
              color: status.binFull
                  ? SalonTheme.danger
                  : Colors.white.withValues(alpha: 0.4),
              fontSize: 11,
              fontWeight: status.binFull ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ],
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
    return _GlassDeviceCard(
      icon: Icons.router_rounded,
      title: router.name,
      badge: router.wanConnected ? 'WAN OK' : 'WAN DOWN',
      accent: accent,
      onTap: () => showHaRouterDetailSheet(context, router: router),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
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

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({required this.status});
  final ServiceProbeResult status;

  @override
  Widget build(BuildContext context) {
    final ok = status.effectiveUp;
    final accent = status.simulatedDown
        ? SalonTheme.sand
        : (ok ? SalonTheme.on : SalonTheme.danger);
    final badge = status.simulatedDown
        ? 'TEST'
        : (ok ? 'EN LIGNE' : 'HORS LIGNE');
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

    return _GlassDeviceCard(
      icon: serviceMonitorIcon(status.icon),
      title: status.name,
      badge: badge,
      accent: accent,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            desc,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.55),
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
            ),
          ),
        ],
      ),
      footer: Row(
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
    );
  }
}
