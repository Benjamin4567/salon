import 'dart:async';

import 'package:flutter/material.dart';

import '../models.dart';
import '../services/home_service.dart';
import '../services/house_inventory.dart';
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
  final _inv = HouseInventory.instance;
  String? _error;
  String? _busyId;
  List<_HouseDevice> _devices = const [];
  bool _loadingExtras = false;
  Timer? _liveSync;

  @override
  void initState() {
    super.initState();
    _devices = _snapshotDevices();
    // Pas de re-scan cloud à chaque ouverture : cache mémoire + sync ON/OFF.
    unawaited(_open());
    _liveSync = Timer.periodic(const Duration(seconds: 10), (_) {
      unawaited(_syncStatusesOnly());
    });
  }

  @override
  void dispose() {
    _liveSync?.cancel();
    super.dispose();
  }

  List<_HouseDevice> _snapshotDevices() {
    final list = <_HouseDevice>[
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
      for (final e in _inv.extras)
        _HouseDevice(
          id: e.config.id,
          name: e.config.name,
          kind: e.config.kind,
          config: e.config,
          onScreen: false,
          on: e.on,
          online: e.online,
          entry: e,
        ),
    ];
    list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  }

  Future<void> _open() async {
    // 1) États immédiats depuis le cache / HomeService.
    if (mounted) {
      setState(() {
        _devices = _snapshotDevices();
        _error = _inv.lastError;
      });
    }

    // 2) Sync ON/OFF seulement.
    await _syncStatusesOnly();

    // 3) Enrichissement Smart Life uniquement si cache vide / expiré.
    if (_inv.needsEnrich) {
      if (mounted) setState(() => _loadingExtras = true);
      await _inv.ensureEnriched(widget.home);
      if (!mounted) return;
      setState(() {
        _devices = _snapshotDevices();
        _loadingExtras = false;
        _error = _inv.lastError;
      });
      await _syncStatusesOnly();
    }
  }

  Future<void> _syncStatusesOnly() async {
    try {
      await _inv.refreshStatuses(widget.home);
    } catch (_) {}
    if (!mounted) return;
    setState(() => _devices = _snapshotDevices());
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
        final entry = d.entry;
        if (entry == null) return;
        await _inv.setExtraOn(entry, next);
        d.on = entry.on;
        d.online = entry.online;
        d.config = entry.config;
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
      insetPadding: const EdgeInsets.symmetric(horizontal: 36, vertical: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: SizedBox(
        width: size.width * 0.88,
        height: size.height * 0.88,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 6, 2),
              child: Row(
                children: [
                  const Icon(Icons.home_outlined, color: SalonTheme.sand, size: 20),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Maison',
                      style: TextStyle(
                        color: SalonTheme.text,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (_loadingExtras)
                    const Padding(
                      padding: EdgeInsets.only(right: 8),
                      child: SizedBox(
                        width: 16,
                        height: 16,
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
              padding: EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: Text(
                'Allumer ou éteindre les appareils de la maison',
                style: TextStyle(color: SalonTheme.muted, fontSize: 12),
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                child: Text(
                  _error!,
                  style: const TextStyle(color: SalonTheme.danger, fontSize: 12),
                ),
              ),
            const Divider(height: 1, color: SalonTheme.line),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                child: _devices.isEmpty
                    ? Center(
                        child: Text(
                          _loadingExtras
                              ? 'Recherche des appareils…'
                              : 'Aucun appareil disponible',
                          style: const TextStyle(color: SalonTheme.muted),
                        ),
                      )
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          final n = _devices.length;
                          final cols = n <= 8
                              ? 4
                              : (n <= 12 ? 4 : (n <= 16 ? 5 : 6));
                          final rows = (n / cols).ceil().clamp(1, 6);
                          const gap = 8.0;
                          final cellW =
                              (constraints.maxWidth - gap * (cols - 1)) / cols;
                          final cellH =
                              (constraints.maxHeight - gap * (rows - 1)) / rows;
                          final ratio = (cellW / cellH).clamp(1.4, 3.4);
                          return GridView.builder(
                            padding: EdgeInsets.zero,
                            physics: const NeverScrollableScrollPhysics(),
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: cols,
                              mainAxisSpacing: gap,
                              crossAxisSpacing: gap,
                              childAspectRatio: ratio,
                            ),
                            itemCount: n,
                            itemBuilder: (context, i) {
                              final d = _devices[i];
                              final busy = _busyId == d.id;
                              return _HouseTile(
                                device: d,
                                busy: busy,
                                onTap: busy
                                    ? null
                                    : () => unawaited(_toggle(d)),
                              );
                            },
                          );
                        },
                      ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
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
    this.entry,
  });

  final String id;
  final String name;
  final String kind;
  DeviceConfig config;
  final bool onScreen;
  bool on;
  bool online;
  final HouseDeviceEntry? entry;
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
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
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
                      width: 14,
                      height: 14,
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
                      size: 15,
                    ),
                  const Spacer(),
                  Text(
                    offline ? '!' : (on ? 'ON' : 'OFF'),
                    style: TextStyle(
                      color: offline
                          ? SalonTheme.danger
                          : (on ? SalonTheme.on : SalonTheme.muted),
                      fontSize: 10,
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
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  height: 1.1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
