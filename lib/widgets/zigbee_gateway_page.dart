import 'dart:async';

import 'package:flutter/material.dart';

import '../services/zigbee_service.dart';
import '../theme.dart';
import 'chrome.dart';

/// Page plein écran — passerelle Zigbee (remplace TYZG1).
class ZigbeeGatewayPage extends StatefulWidget {
  const ZigbeeGatewayPage({super.key});

  @override
  State<ZigbeeGatewayPage> createState() => _ZigbeeGatewayPageState();
}

class _ZigbeeGatewayPageState extends State<ZigbeeGatewayPage> {
  final _svc = ZigbeeService();
  ZigbeeStatus _status = ZigbeeStatus.empty;
  List<ZigbeeDevice> _devices = const [];
  bool _busy = false;
  String? _actionMsg;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
    _poll = Timer.periodic(const Duration(seconds: 3), (_) {
      unawaited(_refresh(silent: true));
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _refresh({bool silent = false}) async {
    if (!silent && mounted) setState(() => _busy = true);
    try {
      final st = await _svc.status();
      List<ZigbeeDevice> devices = _devices;
      if (st.ready) {
        devices = await _svc.devices();
      } else if (!st.donglePresent) {
        devices = const [];
      }
      if (!mounted) return;
      setState(() {
        _status = st;
        _devices = devices;
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _actionMsg = '$e';
      });
    }
  }

  Future<void> _permitJoin() async {
    setState(() {
      _busy = true;
      _actionMsg = 'Ouverture de l’appairage (2 min)…';
    });
    final ok = await _svc.permitJoin(seconds: 120);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _actionMsg = ok
          ? 'Appairage ouvert 2 min — reset ton capteur maintenant.'
          : 'Impossible d’ouvrir l’appairage (gateway prêt ?).';
    });
    await _refresh(silent: true);
  }

  Future<void> _permitOff() async {
    await _svc.permitJoinOff();
    if (!mounted) return;
    setState(() => _actionMsg = 'Appairage fermé.');
    await _refresh(silent: true);
  }

  Future<void> _restart() async {
    setState(() {
      _busy = true;
      _actionMsg = 'Redémarrage du gateway…';
    });
    await _svc.restart();
    await Future<void>.delayed(const Duration(seconds: 2));
    await _refresh();
  }

  Color get _phaseColor {
    switch (_status.phase) {
      case 'ready':
        return SalonTheme.on;
      case 'starting':
      case 'dongle_detected':
      case 'waiting_dongle':
        return SalonTheme.amberGlow;
      case 'missing_dongle':
      case 'not_installed':
      case 'mosquitto_down':
        return SalonTheme.danger;
      default:
        return SalonTheme.muted;
    }
  }

  IconData get _phaseIcon {
    switch (_status.phase) {
      case 'ready':
        return Icons.check_circle_rounded;
      case 'starting':
      case 'dongle_detected':
        return Icons.hourglass_top_rounded;
      case 'waiting_dongle':
      case 'missing_dongle':
        return Icons.usb_rounded;
      default:
        return Icons.hub_rounded;
    }
  }

  String get _phaseTitle {
    switch (_status.phase) {
      case 'ready':
        return 'Gateway prêt';
      case 'starting':
        return 'Démarrage…';
      case 'dongle_detected':
        return 'Clé détectée';
      case 'waiting_dongle':
      case 'missing_dongle':
        return 'Branche la clé USB';
      case 'not_installed':
        return 'Installation requise';
      case 'mosquitto_down':
        return 'Mosquitto arrêté';
      default:
        return 'Passerelle Zigbee';
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = _status;
    final endDevices =
        _devices.where((d) => d.type != 'Coordinator').toList();

    return GlassCard(
      glow: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(child: SectionLabel('Passerelle Zigbee')),
              if (_busy)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                IconButton(
                  onPressed: () => unawaited(_refresh()),
                  icon: const Icon(Icons.refresh, color: SalonTheme.muted),
                  tooltip: 'Actualiser',
                ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 5,
                  child: _HeroPanel(
                    color: _phaseColor,
                    icon: _phaseIcon,
                    title: _phaseTitle,
                    hint: st.hint.isNotEmpty
                        ? st.hint
                        : 'Remplace le Smart Gateway TYZG1.',
                    lux: st.lux,
                    luxName: st.luxName,
                    luxBattery: st.luxBattery,
                    donglePort: st.donglePort,
                    bridge: st.bridge,
                    deviceCount: st.deviceCount,
                    permitJoin: st.permitJoin == true,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  flex: 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _StepsCard(phase: st.phase, ready: st.ready),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _ActionBtn(
                              label: st.permitJoin == true
                                  ? 'Appairage ON'
                                  : 'Autoriser appairage',
                              icon: Icons.link_rounded,
                              filled: true,
                              enabled: st.ready && !_busy,
                              onTap: () => unawaited(_permitJoin()),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _ActionBtn(
                              label: 'Fermer',
                              icon: Icons.link_off_rounded,
                              enabled: st.ready && !_busy,
                              onTap: () => unawaited(_permitOff()),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _ActionBtn(
                        label: 'Redémarrer gateway',
                        icon: Icons.restart_alt_rounded,
                        enabled: !_busy,
                        onTap: () => unawaited(_restart()),
                      ),
                      if (_actionMsg != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          _actionMsg!,
                          style: const TextStyle(
                            color: SalonTheme.accent,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      const SectionLabel('Appareils Zigbee'),
                      const SizedBox(height: 8),
                      Expanded(
                        child: endDevices.isEmpty
                            ? Container(
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.04),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Text(
                                  st.ready
                                      ? 'Aucun appareil — ouvre l’appairage\npuis reset le capteur.'
                                      : 'Les appareils apparaîtront\nquand le gateway sera prêt.',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: SalonTheme.muted,
                                    height: 1.35,
                                  ),
                                ),
                              )
                            : ListView.separated(
                                itemCount: endDevices.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 8),
                                itemBuilder: (context, i) {
                                  final d = endDevices[i];
                                  return Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 12,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.white.withValues(alpha: 0.06),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          d.description
                                                      .toLowerCase()
                                                      .contains('light') ||
                                                  d.model
                                                      .toLowerCase()
                                                      .contains('lux') ||
                                                  d.friendlyName
                                                      .toLowerCase()
                                                      .contains('lumin')
                                              ? Icons.wb_sunny_rounded
                                              : Icons.sensors_rounded,
                                          color: SalonTheme.accent,
                                          size: 22,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                d.friendlyName.isEmpty
                                                    ? d.ieee
                                                    : d.friendlyName,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              Text(
                                                [
                                                  if (d.vendor.isNotEmpty)
                                                    d.vendor,
                                                  if (d.model.isNotEmpty)
                                                    d.model,
                                                  if (d.description.isNotEmpty)
                                                    d.description,
                                                ].join(' · '),
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: SalonTheme.muted,
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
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

class _HeroPanel extends StatelessWidget {
  const _HeroPanel({
    required this.color,
    required this.icon,
    required this.title,
    required this.hint,
    required this.lux,
    required this.luxName,
    required this.luxBattery,
    required this.donglePort,
    required this.bridge,
    required this.deviceCount,
    required this.permitJoin,
  });

  final Color color;
  final IconData icon;
  final String title;
  final String hint;
  final double? lux;
  final String? luxName;
  final double? luxBattery;
  final String? donglePort;
  final String? bridge;
  final int deviceCount;
  final bool permitJoin;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withValues(alpha: 0.22),
            Colors.white.withValues(alpha: 0.04),
          ],
        ),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(icon, color: color, size: 30),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontFamily: SalonTheme.displayFont,
                        fontSize: 28,
                        fontWeight: FontWeight.w400,
                        color: color,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      hint,
                      style: const TextStyle(
                        color: SalonTheme.muted,
                        fontSize: 14,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Spacer(),
          if (lux != null) ...[
            Text(
              'Luminosité',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.55),
                fontSize: 13,
              ),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  lux!.round().toString(),
                  style: const TextStyle(
                    fontFamily: SalonTheme.displayFont,
                    fontSize: 72,
                    fontWeight: FontWeight.w200,
                    color: Colors.white,
                    height: 1,
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(bottom: 12, left: 8),
                  child: Text(
                    'lux',
                    style: TextStyle(
                      color: SalonTheme.muted,
                      fontSize: 22,
                    ),
                  ),
                ),
              ],
            ),
            if (luxName != null)
              Text(
                [
                  luxName,
                  if (luxBattery != null) 'pile ${luxBattery!.round()}%',
                ].join(' · '),
                style: const TextStyle(color: SalonTheme.sandDim, fontSize: 13),
              ),
          ] else ...[
            Icon(
              Icons.lightbulb_outline_rounded,
              size: 64,
              color: Colors.white.withValues(alpha: 0.15),
            ),
            const SizedBox(height: 8),
            const Text(
              'Capteur lux : en attente d’appairage',
              style: TextStyle(color: SalonTheme.muted, fontSize: 15),
            ),
          ],
          const Spacer(),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Chip(
                label: donglePort != null ? 'USB OK' : 'Pas de clé',
                ok: donglePort != null,
              ),
              _Chip(
                label: bridge == 'online' ? 'Bridge online' : 'Bridge off',
                ok: bridge == 'online',
              ),
              _Chip(
                label: '$deviceCount appareil${deviceCount > 1 ? 's' : ''}',
                ok: deviceCount > 0,
              ),
              if (permitJoin)
                const _Chip(label: 'Appairage ouvert', ok: true, accent: true),
            ],
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.ok,
    this.accent = false,
  });

  final String label;
  final bool ok;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final c = accent
        ? SalonTheme.amberGlow
        : (ok ? SalonTheme.on : SalonTheme.muted);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: c.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: c,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _StepsCard extends StatelessWidget {
  const _StepsCard({required this.phase, required this.ready});

  final String phase;
  final bool ready;

  @override
  Widget build(BuildContext context) {
    final step1 = phase != 'missing_dongle' &&
        phase != 'not_installed' &&
        phase != 'mosquitto_down' &&
        phase != 'unknown';
    final fixed = [
      ('1. Branche la Sonoff ZBDongle-P (rallonge USB)', step1 || ready),
      ('2. Attends « Gateway prêt »', ready),
      ('3. Autoriser appairage → reset le capteur lux', ready),
      ('4. Le lux s’affiche ici — TYZG1 remplacé', false),
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Mise en service',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 8),
          for (final s in fixed) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  s.$2 ? Icons.check_circle : Icons.radio_button_unchecked,
                  size: 16,
                  color: s.$2 ? SalonTheme.on : SalonTheme.muted,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    s.$1,
                    style: TextStyle(
                      color: s.$2 ? Colors.white : SalonTheme.muted,
                      fontSize: 13,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
          ],
        ],
      ),
    );
  }
}

class _ActionBtn extends StatelessWidget {
  const _ActionBtn({
    required this.label,
    required this.icon,
    required this.onTap,
    this.enabled = true,
    this.filled = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool enabled;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: filled
          ? (enabled
              ? SalonTheme.accent.withValues(alpha: 0.85)
              : SalonTheme.accent.withValues(alpha: 0.25))
          : Colors.white.withValues(alpha: enabled ? 0.08 : 0.03),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: filled
                    ? Colors.white
                    : (enabled ? Colors.white70 : SalonTheme.muted),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: filled
                        ? Colors.white
                        : (enabled ? Colors.white : SalonTheme.muted),
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
