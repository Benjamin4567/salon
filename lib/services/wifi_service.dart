import 'dart:convert';
import 'dart:io';

/// Gestion Wi‑Fi via NetworkManager (nmcli) sur le Pi.
class WifiService {
  Future<bool> get available async {
    final r = await _run(['nmcli', '-t', '-f', 'DEVICE,TYPE', 'device'],
        allowFail: true);
    return r.exitCode == 0;
  }

  Future<Map<String, dynamic>> status() async {
    if (!await available) {
      return {
        'available': false,
        'connected': false,
        'ssid': null,
        'ip': null,
        'mode': 'unavailable',
        'message': 'NetworkManager (nmcli) introuvable',
      };
    }

    final active = await _run(
      ['nmcli', '-t', '-f', 'NAME,TYPE,DEVICE', 'connection', 'show', '--active'],
      allowFail: true,
    );
    final wifiLines = active.stdout
        .split('\n')
        .where((l) => l.contains(':802-11-wireless:') || l.contains(':wifi:'))
        .toList();

    String? ssid;
    String? device;
    if (wifiLines.isNotEmpty) {
      final parts = wifiLines.first.split(':');
      final name = parts.isNotEmpty ? parts[0] : '';
      device = parts.length > 2 ? parts[2] : null;
      final g = await _run(
        [
          'nmcli',
          '-t',
          '-f',
          '802-11-wireless.ssid',
          'connection',
          'show',
          name,
        ],
        allowFail: true,
      );
      final line = g.stdout.trim();
      final parsedSsid =
          line.contains(':') ? line.split(':').last.trim() : '';
      ssid = parsedSsid.isNotEmpty ? parsedSsid : name;
    }

    String? ip;
    final ethIp = await _ethernetIp();
    final dev = device ?? await _wifiDevice();
    if (dev != null && dev.isNotEmpty) {
      final ipOut = await _run(
        ['nmcli', '-t', '-f', 'IP4.ADDRESS', 'device', 'show', dev],
        allowFail: true,
      );
      for (final line in ipOut.stdout.split('\n')) {
        if (line.startsWith('IP4.ADDRESS')) {
          final v = line.split(':').skip(1).join(':').trim();
          ip = v.split('/').first;
          break;
        }
      }
    }

    return {
      'available': true,
      'connected': wifiLines.isNotEmpty || ethIp != null,
      'ssid': ssid,
      'ip': ethIp ?? ip,
      'wifiIp': ip,
      'ethernetIp': ethIp,
      'device': device ?? await _wifiDevice(),
      'mode': wifiLines.isNotEmpty
          ? 'client'
          : (ethIp != null ? 'ethernet' : 'idle'),
      'message': wifiLines.isNotEmpty
          ? 'Connecté à $ssid'
          : (ethIp != null
              ? 'En ligne via Ethernet ($ethIp)'
              : 'Aucun réseau'),
    };
  }

  Future<List<Map<String, dynamic>>> scan() async {
    if (!await available) return const [];
    final dev = await _wifiDevice();
    if (dev == null) return const [];

    await _run(['nmcli', 'device', 'wifi', 'rescan', 'ifname', dev],
        allowFail: true);
    await Future<void>.delayed(const Duration(seconds: 2));
    final r = await _run([
      'nmcli',
      '-t',
      '-f',
      'SSID,SIGNAL,SECURITY,ACTIVE',
      'device',
      'wifi',
      'list',
      'ifname',
      dev,
    ]);

    final seen = <String>{};
    final out = <Map<String, dynamic>>[];
    for (final raw in r.stdout.split('\n')) {
      if (raw.trim().isEmpty) continue;
      final parts = _splitNmcli(raw);
      if (parts.isEmpty) continue;
      final ssid = parts[0];
      if (ssid.isEmpty || seen.contains(ssid)) continue;
      seen.add(ssid);
      out.add({
        'ssid': ssid,
        'signal': int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0,
        'security': parts.length > 2 ? parts[2] : '',
        'active': (parts.length > 3 ? parts[3] : '') == 'yes',
      });
    }
    out.sort((a, b) => (b['signal'] as int).compareTo(a['signal'] as int));
    return out;
  }

  Future<Map<String, dynamic>> connect({
    required String ssid,
    required String password,
    String country = 'FR',
  }) async {
    if (ssid.trim().isEmpty) {
      throw StateError('SSID vide');
    }
    if (!await available) {
      throw StateError('nmcli indisponible');
    }

    await _run(['rfkill', 'unblock', 'wifi'], allowFail: true);
    await _run(['nmcli', 'radio', 'wifi', 'on'], allowFail: true);
    await _run(['iw', 'reg', 'set', country], allowFail: true);

    final existing = await _run(
      ['nmcli', '-t', '-f', 'NAME', 'connection', 'show'],
      allowFail: true,
    );
    final names = existing.stdout.split('\n').map((e) => e.trim()).toSet();
    if (names.contains(ssid)) {
      await _run(['nmcli', 'connection', 'delete', ssid], allowFail: true);
    }

    final args = <String>[
      'nmcli',
      'device',
      'wifi',
      'connect',
      ssid,
    ];
    if (password.isNotEmpty) {
      args.addAll(['password', password]);
    }
    final r = await _run(args, allowFail: true);
    if (r.exitCode != 0) {
      final add = await _run([
        'nmcli',
        'connection',
        'add',
        'type',
        'wifi',
        'con-name',
        ssid,
        'ifname',
        '*',
        'ssid',
        ssid,
        'wifi-sec.key-mgmt',
        password.isEmpty ? 'none' : 'wpa-psk',
        if (password.isNotEmpty) ...['wifi-sec.psk', password],
        'connection.autoconnect',
        'yes',
      ], allowFail: true);
      if (add.exitCode != 0) {
        throw StateError(
          'Connexion échouée: ${(r.stderr.isNotEmpty ? r.stderr : r.stdout).trim()}',
        );
      }
      final up = await _run(['nmcli', 'connection', 'up', ssid], allowFail: true);
      if (up.exitCode != 0) {
        throw StateError(
          'Activation échouée: ${(up.stderr.isNotEmpty ? up.stderr : up.stdout).trim()}',
        );
      }
    }

    // DNS fixe routeur (évite AdGuard / DHCP qui tombe si le filtre est down).
    await _run([
      'nmcli',
      'connection',
      'modify',
      ssid,
      'ipv4.ignore-auto-dns',
      'yes',
      'ipv4.dns',
      '192.168.0.1',
    ], allowFail: true);
    await _run(['nmcli', 'connection', 'up', ssid], allowFail: true);

    return status();
  }

  Future<String?> _ethernetDevice() async {
    final r = await _run(
      ['nmcli', '-t', '-f', 'DEVICE,TYPE,STATE', 'device'],
      allowFail: true,
    );
    for (final line in r.stdout.split('\n')) {
      final p = line.split(':');
      if (p.length < 3) continue;
      final type = p[1];
      final state = p[2];
      if ((type == 'ethernet' || type == 'eth') &&
          (state == 'connected' || state.startsWith('connected'))) {
        return p[0];
      }
    }
    return null;
  }

  Future<String?> _ethernetIp() async {
    final dev = await _ethernetDevice();
    if (dev == null) return null;
    final ipOut = await _run(
      ['nmcli', '-t', '-f', 'IP4.ADDRESS', 'device', 'show', dev],
      allowFail: true,
    );
    for (final line in ipOut.stdout.split('\n')) {
      if (line.startsWith('IP4.ADDRESS')) {
        final v = line.split(':').skip(1).join(':').trim();
        final ip = v.split('/').first.trim();
        if (ip.isNotEmpty) return ip;
      }
    }
    return null;
  }

  Future<String?> _wifiDevice() async {
    final r = await _run(['nmcli', '-t', '-f', 'DEVICE,TYPE', 'device'],
        allowFail: true);
    for (final line in r.stdout.split('\n')) {
      final p = line.split(':');
      if (p.length >= 2 && (p[1] == 'wifi' || p[1] == '802-11-wireless')) {
        return p[0];
      }
    }
    return null;
  }

  List<String> _splitNmcli(String line) {
    final out = <String>[];
    final buf = StringBuffer();
    var escape = false;
    for (final c in line.split('')) {
      if (escape) {
        buf.write(c);
        escape = false;
      } else if (c == '\\') {
        escape = true;
      } else if (c == ':') {
        out.add(buf.toString());
        buf.clear();
      } else {
        buf.write(c);
      }
    }
    out.add(buf.toString());
    return out;
  }

  Future<({int exitCode, String stdout, String stderr})> _run(
    List<String> cmd, {
    bool allowFail = false,
  }) async {
    try {
      final p = await Process.run(cmd.first, cmd.skip(1).toList(),
          runInShell: false);
      final result = (
        exitCode: p.exitCode,
        stdout: p.stdout?.toString() ?? '',
        stderr: p.stderr?.toString() ?? '',
      );
      if (!allowFail && result.exitCode != 0) {
        throw ProcessException(
          cmd.first,
          cmd.skip(1).toList(),
          result.stderr.isNotEmpty ? result.stderr : result.stdout,
          result.exitCode,
        );
      }
      return result;
    } on ProcessException {
      rethrow;
    } catch (e) {
      if (allowFail) {
        return (exitCode: 1, stdout: '', stderr: '$e');
      }
      rethrow;
    }
  }
}

String wifiDebugEncode(Object o) => const JsonEncoder.withIndent('  ').convert(o);
