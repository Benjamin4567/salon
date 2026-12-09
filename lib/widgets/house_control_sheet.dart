import 'dart:async';

import 'package:flutter/material.dart';

import '../models.dart';
import '../services/home_service.dart';
import '../services/tuya_local_service.dart';
import '../theme.dart';

/// Popup long-clic lumière : contrôler les appareils maison.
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
  bool _enriching = false;
  String? _error;
  String? _busyId;
  List<_HouseDevice> _devices = const [];

  @override
  void initState() {
    super.initState();
    // Affiche tout de suite les appareils déjà sur le mural.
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
    unawaited(_enrichFromSmartLife());
  }

  Future<void> _enrichFromSmartLife() async {
    final cfg = widget.home.config.tuya;
    if (cfg.accessId.trim().isEmpty || cfg.accessSecret.trim().isEmpty) {
      return;
    }
    if (!mounted) return;
    setState(() {
      _enriching = true;
      _error = null;
    });
    try {
      final result = await _local
          .cloudKeys(
            accessId: cfg.accessId,
            accessSecret: cfg.accessSecret,
            region: 'eu',
          )
          .timeout(const Duration(seconds: 8));
      if (!mounted) return;
      if (result['ok'] != true) {
        setState(() {
          _enriching = false;
          _error = '${result['error'] ?? 'Scan Smart Life impossible'}';
        });
        return;
      }

      final byTuyaId = <String, _HouseDevice>{
        for (final d in _devices)
          if ((d.config.tuyaDeviceId ?? '').trim().isNotEmpty)
            d.config.tuyaDeviceId!.trim(): d,
      };
      final next = List<_HouseDevice>.from(_devices);
      final found = (result['devices'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e));
      for (final raw in found) {
        final tid = '${raw['id'] ?? ''}'.trim();
        if (tid.isEmpty || byTuyaId.containsKey(tid)) continue;
        final key = '${raw['localKey'] ?? ''}'.trim();
        if (key.isEmpty) continue;
        final name = '${raw['name'] ?? tid}'.trim();
        final blob = '${raw['category'] ?? ''} $name'.toLowerCase();
        if (blob.contains('sensor') ||
            blob.contains('temp') ||
            blob.contains('humid')) {
          continue;
        }
        final ip = '${raw['ip'] ?? ''}'.trim();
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
        next.add(
          _HouseDevice(
            id: device.id,
            name: device.name,
            kind: device.kind,
            config: device,
            onScreen: false,
            on: false,
            online: true,
          ),
        );
      }
      next.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
      setState(() {
        _devices = next;
        _enriching = false;
      });
    } on TimeoutException {
      if (!mounted) return;
      setState(() {
        _enriching = false;
        _error = 'Scan trop long — appareils locaux uniquement';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _enriching = false;
        _error = e.toString().replaceFirst('Bad state: ', '');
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
        final ip = await _local
            .setSwitch(d.config, next)
            .timeout(const Duration(seconds: 12));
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
                  if (_enriching)
                    const Padding(
                      padding: EdgeInsets.only(right: 8),
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: SalonTheme.sand,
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
              child: _devices.isEmpty
                  ? Center(
                      child: Text(
                        _enriching
                            ? 'Recherche des appareils…'
                            : 'Aucun appareil disponible',
                        style: const TextStyle(color: SalonTheme.muted),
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
