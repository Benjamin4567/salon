import 'dart:io';

import 'wifi_service.dart';

class SystemHealth {
  const SystemHealth({
    required this.wifiOk,
    required this.wifiLabel,
    required this.adminUrl,
    required this.timeLabel,
  });

  final bool wifiOk;
  final String wifiLabel;
  final String adminUrl;
  final String timeLabel;

  static Future<SystemHealth> probe() async {
    final wifi = WifiService();
    String wifiLabel = 'Wi‑Fi inconnu';
    var wifiOk = false;
    try {
      final st = await wifi.status();
      wifiOk = st['connected'] == true;
      wifiLabel = st['message']?.toString() ?? wifiLabel;
      final ip = st['ip']?.toString();
      final admin = ip != null && ip.isNotEmpty
          ? 'http://$ip:8080'
          : 'http://salon.local:8080';
      final now = DateTime.now();
      final timeLabel =
          '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')} (local)';
      return SystemHealth(
        wifiOk: wifiOk,
        wifiLabel: wifiLabel,
        adminUrl: admin,
        timeLabel: timeLabel,
      );
    } catch (_) {
      String? ip;
      try {
        for (final iface in await NetworkInterface.list()) {
          for (final addr in iface.addresses) {
            if (addr.type == InternetAddressType.IPv4 && !addr.isLoopback) {
              ip = addr.address;
              break;
            }
          }
          if (ip != null) break;
        }
      } catch (_) {}
      return SystemHealth(
        wifiOk: false,
        wifiLabel: 'Wi‑Fi indisponible',
        adminUrl: ip != null ? 'http://$ip:8080' : 'http://salon.local:8080',
        timeLabel: DateTime.now().toIso8601String(),
      );
    }
  }
}
