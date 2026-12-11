import 'dart:convert';
import 'dart:io';

/// Résultat d’une auth Active Directory (via `ldap_auth.py` / ldapsearch).
class LdapAuthResult {
  const LdapAuthResult({
    required this.ok,
    this.role = 'viewer',
    this.username = '',
    this.displayName = '',
    this.error,
  });

  final bool ok;
  final String role; // admin | viewer
  final String username;
  final String displayName;
  final String? error;

  bool get isAdmin => role == 'admin';
}

/// Auth AD pour le portail — le Pi est joint au domaine (SSSD) ;
/// la vérif mot de passe / groupes passe par LDAPS (même annuaire).
class LdapAuthService {
  LdapAuthService({this.scriptPath});

  /// Chemin absolu optionnel ; sinon candidates sous /opt/salon etc.
  final String? scriptPath;

  static bool get enabled {
    final raw = (Platform.environment['LDAP_ENABLED'] ?? 'true').trim().toLowerCase();
    return raw == '1' || raw == 'true' || raw == 'yes' || raw == 'on';
  }

  Future<String?> _resolveScript() async {
    final candidates = <String>[
      if (scriptPath != null && scriptPath!.trim().isNotEmpty) scriptPath!.trim(),
      '/opt/salon/ldap_auth.py',
      '${Directory.current.path}/ldap_auth.py',
      '${Directory.current.path}/pi/ldap_auth.py',
    ];
    for (final path in candidates) {
      if (await File(path).exists()) return path;
    }
    return null;
  }

  Future<LdapAuthResult> authenticate(String username, String password) async {
    if (!enabled) {
      return const LdapAuthResult(ok: false, error: 'ldap_disabled');
    }
    final script = await _resolveScript();
    if (script == null) {
      return const LdapAuthResult(ok: false, error: 'ldap_script_missing');
    }

    try {
      final proc = await Process.start(
        'python3',
        [script],
        environment: _ldapEnv(),
        runInShell: false,
      );
      proc.stdin.add(
        utf8.encode(
          jsonEncode({
            'username': username,
            'password': password,
          }),
        ),
      );
      await proc.stdin.close();

      final stdout = await proc.stdout.transform(utf8.decoder).join();
      final stderr = await proc.stderr.transform(utf8.decoder).join();
      final code = await proc.exitCode.timeout(const Duration(seconds: 15));

      Map<String, dynamic> map = {};
      try {
        final line = stdout.trim().split('\n').lastWhere(
              (e) => e.trim().isNotEmpty,
              orElse: () => '{}',
            );
        map = jsonDecode(line) as Map<String, dynamic>;
      } catch (_) {
        final detail = (stderr.trim().isEmpty ? stdout : stderr).trim();
        final clipped =
            detail.length > 160 ? detail.substring(0, 160) : detail;
        return LdapAuthResult(
          ok: false,
          error: clipped.isEmpty ? 'ldap_bad_response' : 'ldap_bad_response:$clipped',
        );
      }

      if (map['ok'] != true) {
        return LdapAuthResult(
          ok: false,
          error: (map['error'] ?? 'auth_failed').toString(),
        );
      }
      if (code != 0 && map['ok'] != true) {
        return LdapAuthResult(ok: false, error: 'exit_$code');
      }

      return LdapAuthResult(
        ok: true,
        role: (map['role'] as String? ?? 'viewer').trim() == 'admin'
            ? 'admin'
            : 'viewer',
        username: (map['username'] as String? ?? username).trim().toLowerCase(),
        displayName: (map['displayName'] as String? ?? username).trim(),
      );
    } catch (e) {
      return LdapAuthResult(ok: false, error: e.toString());
    }
  }

  Map<String, String> _ldapEnv() {
    final env = Map<String, String>.from(Platform.environment);
    env.putIfAbsent('LDAP_URL', () => 'ldaps://192.168.0.34:636');
    env.putIfAbsent('LDAP_DOMAIN', () => 'sora.local');
    env.putIfAbsent('LDAP_BASE_DN', () => 'DC=sora,DC=local');
    env.putIfAbsent('LDAP_ADMIN_GROUP', () => 'Domain Admins');
    env.putIfAbsent('LDAP_ACCESS_GROUP', () => 'salon');
    env.putIfAbsent('LDAPTLS_REQCERT', () => 'never');
    return env;
  }
}
