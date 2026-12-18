import 'package:flutter/material.dart';

import '../services/ha_lan_devices.dart';
import '../theme.dart';

Future<void> showHaPrinterDetailSheet(
  BuildContext context, {
  required HaPrinterStatus printer,
}) {
  return _showHaDeviceDetail(
    context,
    title: printer.name,
    subtitle: printer.stateLabel,
    icon: Icons.print_rounded,
    accent: printer.ok ? SalonTheme.on : SalonTheme.danger,
    details: printer.details,
    headerExtra: _TonerBars(toners: printer.toners),
  );
}

Future<void> showHaRouterDetailSheet(
  BuildContext context, {
  required HaRouterStatus router,
}) {
  return _showHaDeviceDetail(
    context,
    title: router.name,
    subtitle: router.wanConnected ? 'WAN connecté' : 'WAN coupé',
    icon: Icons.router_rounded,
    accent: router.ok ? SalonTheme.on : SalonTheme.danger,
    details: router.details,
    headerExtra: Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        [
          if (router.externalIp != null && router.externalIp != '0.0.0.0')
            'IP ${router.externalIp}',
          if (router.downloadLabel != null) '↓ ${router.downloadLabel}',
          if (router.uploadLabel != null) '↑ ${router.uploadLabel}',
          if (router.uptimeLabel != null) 'Uptime ${router.uptimeLabel}',
        ].join('  ·  '),
        style: const TextStyle(color: SalonTheme.muted, fontSize: 13),
      ),
    ),
  );
}

Future<void> _showHaDeviceDetail(
  BuildContext context, {
  required String title,
  required String subtitle,
  required IconData icon,
  required Color accent,
  required List<HaDetailRow> details,
  Widget? headerExtra,
}) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black54,
    builder: (ctx) {
      final size = MediaQuery.sizeOf(ctx);
      return Dialog(
        backgroundColor: const Color(0xFF151922),
        insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: SizedBox(
          width: size.width * 0.94,
          height: size.height * 0.88,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 8, 8),
                child: Row(
                  children: [
                    Icon(icon, color: accent, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              color: SalonTheme.text,
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            subtitle,
                            style: const TextStyle(
                              color: SalonTheme.muted,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).maybePop(),
                      icon: const Icon(Icons.close, color: SalonTheme.muted),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: SalonTheme.line),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (headerExtra != null) headerExtra,
                      const Padding(
                        padding: EdgeInsets.only(bottom: 6, left: 2),
                        child: Text(
                          'Informations Home Assistant',
                          style: TextStyle(
                            color: SalonTheme.sandDim,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFF1B202B),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: SalonTheme.line),
                          ),
                          child: details.isEmpty
                              ? const Center(
                                  child: Text(
                                    'Aucune donnée',
                                    style: TextStyle(color: SalonTheme.muted),
                                  ),
                                )
                              : ListView.separated(
                                  padding:
                                      const EdgeInsets.fromLTRB(14, 8, 14, 8),
                                  itemCount: details.length,
                                  separatorBuilder: (_, __) => Divider(
                                    height: 1,
                                    color: Colors.white.withValues(alpha: 0.06),
                                  ),
                                  itemBuilder: (context, i) {
                                    final d = details[i];
                                    return Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 10,
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            _iconFor(d.icon),
                                            color: SalonTheme.sand,
                                            size: 18,
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              d.label,
                                              style: const TextStyle(
                                                color: SalonTheme.text,
                                                fontSize: 14,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ),
                                          Flexible(
                                            child: Text(
                                              d.value,
                                              textAlign: TextAlign.right,
                                              style: const TextStyle(
                                                color: SalonTheme.muted,
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

IconData _iconFor(String? key) {
  return switch (key) {
    'print' => Icons.print_rounded,
    'info' => Icons.info_outline_rounded,
    'schedule' => Icons.schedule_rounded,
    'link' => Icons.link_rounded,
    'toner' => Icons.opacity_rounded,
    'warning' => Icons.warning_amber_rounded,
    _ => Icons.sensors_rounded,
  };
}

class _TonerBars extends StatelessWidget {
  const _TonerBars({required this.toners});
  final List<HaTonerLevel> toners;

  Color _color(String color) {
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
    if (toners.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        children: [
          for (final t in toners)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: 72,
                    child: Text(
                      t.label ?? t.color,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.55),
                        fontSize: 12,
                      ),
                    ),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: ((t.percent ?? 0).clamp(0, 100)) / 100.0,
                        minHeight: 8,
                        backgroundColor: Colors.white.withValues(alpha: 0.08),
                        color: _color(t.color),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 40,
                    child: Text(
                      t.percent == null ? '—' : '${t.percent}%',
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        color: SalonTheme.text,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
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
