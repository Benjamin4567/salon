import '../models.dart';
import 'home_service.dart';
import 'tuya_local_service.dart';

/// Inventaire Maison en mémoire : liste + ON/OFF, sync en arrière-plan.
/// Le scan Smart Life ne se refait que si le cache est vide ou trop vieux.
class HouseInventory {
  HouseInventory._();
  static final HouseInventory instance = HouseInventory._();

  static const enrichMaxAge = Duration(hours: 6);

  final _local = TuyaLocalService();
  final List<HouseDeviceEntry> extras = [];
  DateTime? lastEnrichAt;
  bool enriching = false;
  String? lastError;
  bool _statusBusy = false;

  bool get hasCache => extras.isNotEmpty || lastEnrichAt != null;

  bool get needsEnrich {
    if (lastEnrichAt == null && extras.isEmpty) return true;
    final at = lastEnrichAt;
    if (at == null) return true;
    return DateTime.now().difference(at) > enrichMaxAge;
  }

  /// Scan cloud une seule fois (ou si cache expiré).
  Future<void> ensureEnriched(HomeService home) async {
    if (enriching) return;
    if (!needsEnrich) return;
    final cfg = home.config.tuya;
    if (cfg.accessId.trim().isEmpty || cfg.accessSecret.trim().isEmpty) {
      lastEnrichAt = DateTime.now();
      return;
    }
    enriching = true;
    lastError = null;
    try {
      final result = await _local
          .cloudKeys(
            accessId: cfg.accessId,
            accessSecret: cfg.accessSecret,
            region: 'eu',
          )
          .timeout(const Duration(seconds: 10));
      if (result['ok'] != true) {
        lastError = '${result['error'] ?? 'Scan Smart Life impossible'}';
        return;
      }

      final onScreenIds = <String>{
        for (final d in home.controllableDevices)
          if ((d.tuyaDeviceId ?? '').trim().isNotEmpty) d.tuyaDeviceId!.trim(),
      };
      final prevById = {
        for (final e in extras) e.config.tuyaDeviceId!.trim(): e,
      };
      final next = <HouseDeviceEntry>[];
      final found = (result['devices'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e));
      for (final raw in found) {
        final tid = '${raw['id'] ?? ''}'.trim();
        if (tid.isEmpty || onScreenIds.contains(tid)) continue;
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
        final prev = prevById[tid];
        final device = DeviceConfig(
          id: 'tuya-$tid',
          name: name.isEmpty ? tid : name,
          kind: 'light',
          provider: 'tuya',
          tuyaDeviceId: tid,
          tuyaLocalKey: key,
          tuyaLocalIp: ip.isEmpty ? prev?.config.tuyaLocalIp : ip,
          tuyaSwitchCode: prev?.config.tuyaSwitchCode ?? 'switch_1',
        );
        next.add(
          HouseDeviceEntry(
            config: device,
            on: prev?.on ?? false,
            online: prev?.online ?? false,
          ),
        );
      }
      next.sort(
        (a, b) =>
            a.config.name.toLowerCase().compareTo(b.config.name.toLowerCase()),
      );
      extras
        ..clear()
        ..addAll(next);
      lastEnrichAt = DateTime.now();
    } catch (e) {
      lastError = e.toString().replaceFirst('Bad state: ', '');
    } finally {
      enriching = false;
    }
  }

  /// Met à jour ON/OFF mural + extras (appelé toutes les 10 s).
  Future<void> refreshStatuses(HomeService home) async {
    if (_statusBusy || home.busyLock) return;
    _statusBusy = true;
    try {
      await home.refreshStates();
      for (final e in extras) {
        if (!e.config.hasLocalTuya) continue;
        try {
          final local = await _local
              .fetchState(e.config)
              .timeout(const Duration(seconds: 6));
          e.on = local.state.on;
          e.online = local.state.online;
          if ((local.ip ?? '').isNotEmpty) {
            e.config = e.config.copyWith(tuyaLocalIp: local.ip);
          }
        } catch (_) {
          e.online = false;
        }
      }
    } finally {
      _statusBusy = false;
    }
  }

  Future<void> setExtraOn(HouseDeviceEntry entry, bool on) async {
    final ip = await _local
        .setSwitch(entry.config, on)
        .timeout(const Duration(seconds: 12));
    if ((ip ?? '').isNotEmpty) {
      entry.config = entry.config.copyWith(tuyaLocalIp: ip);
    }
    entry.on = on;
    entry.online = true;
  }
}

class HouseDeviceEntry {
  HouseDeviceEntry({
    required this.config,
    this.on = false,
    this.online = false,
  });

  DeviceConfig config;
  bool on;
  bool online;
}
