import 'dart:async';

import 'package:flutter/material.dart';

import '../models.dart';
import '../services/home_service.dart';
import '../services/tuya_local_service.dart';
import '../theme.dart';

/// Popup long-clic lumière : contrôler tous les appareils maison (Smart Life).
Future<void> showHouseControlSheet(
  BuildContext context, {
  required HomeService home,
}) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black54,
    builder: (ctx) => HouseControlSheet(home: home),
  );
}

class HouseControlSheet extends StatefulWidget {
  const HouseControlSheet({super.key, required this.home});

  final HomeService home;

  @override
  State<HouseControlSheet> createState() => _HouseControlSheetState();
}

class _HouseControlSheetState extends State<HouseControlSheet> {
  final _local = TuyaLocalService();
  bool _loading = true;
  String? _error;
  String? _busyId;
  List<_HouseDevice> _devices = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final configured = <_HouseDevice>[
        for (final d in widget.home.controllableDevices)
          _HouseDevice(
            id: d.id,
            name: d.name,
            kind: d.kind,
            config: d,
            onScreen: true,
          ),
      ];
      final byTuyaId = {
        for (final d in configured)
          if ((d.config.tuyaDeviceId ?? '').trim().isNotEmpty)
            d.config.tuyaDeviceId!.trim(): d,
      };

      final cfg = widget.home.config.tuya;
      if (cfg.accessId.trim().isNotEmpty &&
          cfg.accessSecret.trim().isNotEmpty) {
        final result = await _local.cloudKeys(
          accessId: cfg.accessId,
          accessSecret: cfg.accessSecret,
          region: 'eu',
        );
        if (result['ok'] == true) {
          final found = (result['devices'] as List? ?? const [])
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e));
          for (final raw in found) {
            final tid = '${raw['id'] ?? ''}'.trim();
            if (tid.isEmpty) continue;
            final key = '${raw['localKey'] ?? ''}'.trim();
            if (key.isEmpty) continue;
            final name = '${raw['name'] ?? tid}'.trim();
            final category = '${raw['category'] ?? raw['kind'] ?? 'light'}'
                .trim()
                .toLowerCase();
            final isSensor = category.contains('sensor') ||
                name.toLowerCase().contains('sensor') ||
                name.toLowerCase().contains('temp');
            if (isSensor) continue;
            final ip = '${raw['ip'] ?? ''}'.trim();
            final existing = byTuyaId[tid];
            if (existing != null) {
              // Enrichit IP/clé si besoin.
              continue;
            }
            final device = DeviceConfig(
              id: 'tuya-$tid',
              name: name.isEmpty ? tid : name,
              kind: 'light',
              provider: 'tuya',
              tuyaDeviceId: tid,
              tuyaLocalKey: key,
              tuyaLocalIp: ip.isEmpty ? null : ip,
              tuyaSwitchCode: 'switch_led',
            );
            configured.add(
              _HouseDevice(
                id: device.id,
                name: device.name,
                kind: device.kind,
                config: device,
                onScreen: false,
              ),
            );
          }
        }
      }

      configured.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );

      // États initiaux.
      for (final d in configured) {
        if (d.onScreen) {
          d.on = widget.home.lightState(d.config.id).on;
          d.online = widget.home.lightState(d.config.id).online;
        } else {
          try {
            final got = await _local.fetchState(d.config);
            d.on = got.state.on;
            d.online = got.state.online;
            if ((got.ip ?? '').isNotEmpty) {
              d.config = d.config.copyWith(tuyaLocalIp: got.ip);
            }
          } catch (_) {
            d.online = false;
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _devices = configured;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString().replaceFirst('Bad state: ', '');
        _devices = [
          for (final d in widget.home.controllableDevices)
            _HouseDevice(
              id: d.id,
              name: d.name,
              kind: d.kind,
              config: d,
              onScreen: true,
              on: widget.home.lightState(d.id).on,
              online: widget.home.lightState(d.id).online,
            ),
        ];
      });
    }
  }

  Future<void> _toggle(_HouseDevice d) async {
    if (_busyId != null) return;
    setState(() => _busyId = d.id);
    try {
      final next = !d.on;
      if (d.onScreen) {
        await widget.home.setOn(d.config.id, next);
        d.on = widget.home.lightState(d.config.id).on;
        d.online = widget.home.lightState(d.config.id).online;
      } else {
        final ip = await _local.setSwitch(d.config, next);
        if ((ip ?? '').isNotEmpty) {
          d.config = d.config.copyWith(tuyaLocalIp: ip);
        }
        d.on = next;
        d.online = true;
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceFirst('Bad state: ', '');
        });
      }
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return Dialog(
      backgroundColor: const Color(0xFF151922),
      insetPadding: const EdgeInsets.symmetric(horizontal: 48, vertical: 28),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: SizedBox(
        width: size.width * 0.78,
        height: size.height * 0.82,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 16, 8, 8),
              child: Row(
                children: [
                  const Icon(Icons.home_outlined, color: SalonTheme.sand),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Maison',
                      style: TextStyle(
                        color: SalonTheme.text,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.close, color: SalonTheme.muted),
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(22, 0, 22, 10),
              child: Text(
                'Allumer ou éteindre les appareils de la maison',
                style: TextStyle(color: SalonTheme.muted, fontSize: 13),
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 0, 22, 8),
                child: Text(
                  _error!,
                  style: const TextStyle(color: SalonTheme.danger, fontSize: 12),
                ),
              ),
            const Divider(height: 1, color: SalonTheme.line),
            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(color: SalonTheme.sand),
                    )
                  : _devices.isEmpty
                      ? const Center(
                          child: Text(
                            'Aucun appareil disponible',
                            style: TextStyle(color: SalonTheme.muted),
                          ),
                        )
                      : GridView.builder(
                          padding: const EdgeInsets.all(18),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                            childAspectRatio: 1.55,
                          ),
                          itemCount: _devices.length,
                          itemBuilder: (context, i) {
                            final d = _devices[i];
                            final busy = _busyId == d.id;
                            return _HouseTile(
                              device: d,
                              busy: busy,
                              onTap: busy ? null : () => unawaited(_toggle(d)),
                            );
                          },
                        ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
              child: Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: const Text('Fermer'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HouseDevice {
  _HouseDevice({
    required this.id,
    required this.name,
    required this.kind,
    required this.config,
    required this.onScreen,
    this.on = false,
    this.online = true,
  });

  final String id;
  final String name;
  final String kind;
  DeviceConfig config;
  final bool onScreen;
  bool on;
  bool online;
}

class _HouseTile extends StatelessWidget {
  const _HouseTile({
    required this.device,
    required this.busy,
    required this.onTap,
  });

  final _HouseDevice device;
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final on = device.on;
    final offline = !device.online;
    final accent = offline
        ? SalonTheme.danger
        : (on ? SalonTheme.on : SalonTheme.muted);
    return Material(
      color: offline
          ? SalonTheme.surfaceDanger
          : (on ? SalonTheme.surfaceOn : const Color(0xFF1A2433)),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: offline
                  ? SalonTheme.danger.withValues(alpha: 0.35)
                  : Colors.white.withValues(alpha: 0.08),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (busy)
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: SalonTheme.sand,
                      ),
                    )
                  else
                    Icon(
                      offline
                          ? Icons.cloud_off_outlined
                          : (on ? Icons.lightbulb : Icons.lightbulb_outline),
                      color: accent,
                      size: 18,
                    ),
                  const Spacer(),
                  Text(
                    offline ? '!' : (on ? 'ON' : 'OFF'),
                    style: TextStyle(
                      color: offline
                          ? SalonTheme.danger
                          : (on ? SalonTheme.on : SalonTheme.muted),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                device.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: SalonTheme.text,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  height: 1.15,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
