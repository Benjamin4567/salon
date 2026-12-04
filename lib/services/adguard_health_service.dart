import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models.dart';

enum AdGuardAlertKind { none, down, protectionOff }

class AdGuardEndpointHealth {
  const AdGuardEndpointHealth({
    required this.role,
    required this.host,
    required this.httpPort,
    required this.reachable,
    this.protectionEnabled,
    this.detail,
  });

  final String role; // primaire | secondaire
  final String host;
  final int httpPort;
  final bool reachable;
  final bool? protectionEnabled;
  final String? detail;

  bool get protectionOff => reachable && protectionEnabled == false;
}

class AdGuardHealth {
  const AdGuardHealth({
    required this.endpoints,
    this.checkedAt,
  });

  final List<AdGuardEndpointHealth> endpoints;
  final DateTime? checkedAt;

  bool get anyReachable => endpoints.any((e) => e.reachable);
  bool get allDown =>
      endpoints.isNotEmpty && endpoints.every((e) => !e.reachable);
  bool get anyDown => endpoints.any((e) => !e.reachable);
  bool get anyProtectionOff => endpoints.any((e) => e.protectionOff);

  List<AdGuardEndpointHealth> get protectionOffHosts =>
      endpoints.where((e) => e.protectionOff).toList();

  List<AdGuardEndpointHealth> get downHosts =>
      endpoints.where((e) => !e.reachable).toList();

  String get hostSummary {
    final bad = downHosts.isNotEmpty
        ? downHosts
        : (protectionOffHosts.isNotEmpty ? protectionOffHosts : endpoints);
    return bad.map((e) => '${e.role}:${e.host}').join(' · ');
  }

  String get detail {
    if (endpoints.isEmpty) return 'Aucun AdGuard configuré';
    return endpoints
        .map((e) => '${e.role} ${e.host}: ${e.detail ?? "?"}')
        .join('\n');
  }

  bool get ok => !anyDown && !anyProtectionOff;

  AdGuardAlertKind get alert {
    if (anyDown) return AdGuardAlertKind.down;
    if (anyProtectionOff) return AdGuardAlertKind.protectionOff;
    return AdGuardAlertKind.none;
  }
}

/// Surveille AdGuard primaire + secondaire (DNS + API).
///
/// Indisponible = DNS :53 mort **ou** API HTTP injoignable / non-OK
/// (quand user/mdp sont configurés). Sinon on rate l’alerte si le port
/// UI a changé alors que :53 répond encore.
class AdGuardHealthService {
  AdGuardHealthService(this.config);

  AppConfig config;

  void updateConfig(AppConfig next) => config = next;

  bool get enabled {
    if (!config.adguardMonitorEnabled) return false;
    return _targets().isNotEmpty;
  }

  List<({String role, String host, int port})> _targets() {
    final out = <({String role, String host, int port})>[];
    final primary = config.adguardHost.trim();
    if (primary.isNotEmpty) {
      out.add((
        role: 'primaire',
        host: primary,
        port: config.adguardHttpPort.clamp(1, 65535),
      ));
    }
    final secondary = config.adguardSecondaryHost.trim();
    if (secondary.isNotEmpty) {
      out.add((
        role: 'secondaire',
        host: secondary,
        port: config.adguardSecondaryHttpPort.clamp(1, 65535),
      ));
    }
    return out;
  }

  Future<AdGuardHealth> probe() async {
    if (!enabled) {
      return AdGuardHealth(
        endpoints: const [],
        checkedAt: DateTime.now(),
      );
    }
    final list = <AdGuardEndpointHealth>[];
    for (final t in _targets()) {
      list.add(await _probeOne(t.role, t.host, t.port));
    }
    return AdGuardHealth(endpoints: list, checkedAt: DateTime.now());
  }

  Future<AdGuardEndpointHealth> _probeOne(
    String role,
    String host,
    int httpPort,
  ) async {
    var dnsOk = false;
    try {
      final sock = await Socket.connect(
        host,
        53,
        timeout: const Duration(seconds: 2),
      );
      sock.destroy();
      dnsOk = true;
    } catch (_) {
      dnsOk = false;
    }

    final user = config.adguardUsername.trim();
    final pass = config.adguardPassword;
    final wantApi = user.isNotEmpty;

    if (!dnsOk && !wantApi) {
      return AdGuardEndpointHealth(
        role: role,
        host: host,
        httpPort: httpPort,
        reachable: false,
        detail: 'DNS :53 injoignable',
      );
    }

    if (!wantApi) {
      // Mode DNS-only : pas d’identifiants → on ne peut pas vérifier l’API.
      return AdGuardEndpointHealth(
        role: role,
        host: host,
        httpPort: httpPort,
        reachable: dnsOk,
        detail: dnsOk
            ? 'DNS OK · user/mdp AdGuard manquants (API non vérifiée)'
            : 'DNS :53 injoignable',
      );
    }

    // Identifiants présents : l’API doit répondre, sinon = indisponible.
    try {
      final uri = Uri(
        scheme: 'http',
        host: host,
        port: httpPort == 80 ? null : httpPort,
        path: '/control/status',
      );
      final basic = base64.encode(utf8.encode('$user:$pass'));
      final res = await http
          .get(
            uri,
            headers: {
              'Authorization': 'Basic $basic',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 4));

      if (res.statusCode == 401 || res.statusCode == 403) {
        // Auth refusée : AdGuard tourne, mais on ne peut pas lire la protection.
        // On ne déclenche pas « down » (sinon alerte permanente), mais on
        // signale le détail. DNS mort + auth fail reste down via dnsOk.
        if (!dnsOk) {
          return AdGuardEndpointHealth(
            role: role,
            host: host,
            httpPort: httpPort,
            reachable: false,
            detail: 'DNS mort · API auth refusée',
          );
        }
        return AdGuardEndpointHealth(
          role: role,
          host: host,
          httpPort: httpPort,
          reachable: true,
          detail: 'DNS OK · auth API refusée (vérifie user/mdp)',
        );
      }

      if (res.statusCode >= 300) {
        return AdGuardEndpointHealth(
          role: role,
          host: host,
          httpPort: httpPort,
          reachable: false,
          detail: 'API HTTP ${res.statusCode} (port $httpPort)'
              '${dnsOk ? "" : " · DNS mort aussi"}',
        );
      }

      // Install wizard / HTML au lieu de JSON → pas prêt.
      final body = res.body.trim();
      if (body.startsWith('<') || body.contains('install.html')) {
        return AdGuardEndpointHealth(
          role: role,
          host: host,
          httpPort: httpPort,
          reachable: false,
          detail: 'AdGuard en installation (wizard) — pas prêt',
        );
      }

      final map = jsonDecode(body) as Map<String, dynamic>;
      final protection = map['protection_enabled'] == true;
      return AdGuardEndpointHealth(
        role: role,
        host: host,
        httpPort: httpPort,
        reachable: true,
        protectionEnabled: protection,
        detail: protection
            ? 'DNS OK · protection active'
            : 'DNS OK · protection DÉSACTIVÉE',
      );
    } catch (e) {
      return AdGuardEndpointHealth(
        role: role,
        host: host,
        httpPort: httpPort,
        reachable: false,
        detail: dnsOk
            ? 'API :$httpPort injoignable (DNS répond encore)'
            : 'DNS :53 + API :$httpPort injoignables',
      );
    }
  }

  /// Réactive la protection sur un hôte (API AdGuard).
  Future<String> enableProtection({
    required String host,
    required int httpPort,
  }) async {
    final user = config.adguardUsername.trim();
    final pass = config.adguardPassword;
    if (user.isEmpty) {
      throw StateError('Identifiants AdGuard manquants');
    }
    final uri = Uri(
      scheme: 'http',
      host: host,
      port: httpPort == 80 ? null : httpPort,
      path: '/control/protection',
    );
    final basic = base64.encode(utf8.encode('$user:$pass'));
    final res = await http
        .post(
          uri,
          headers: {
            'Authorization': 'Basic $basic',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({'enabled': true, 'duration': 0}),
        )
        .timeout(const Duration(seconds: 6));
    if (res.statusCode >= 300) {
      throw StateError('AdGuard HTTP ${res.statusCode}: ${res.body}');
    }
    return 'Protection réactivée sur $host';
  }
}
