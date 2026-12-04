import 'dart:convert';
import 'dart:io';

import 'password_hasher.dart';
import 'secret_crypto.dart';

class SecurityState {
  SecurityState({
    this.adminUser = 'admin',
    this.passwordHash = '',
    this.totpSecret = '',
    this.setupComplete = false,
  });

  String adminUser;
  String passwordHash;

  /// Base32 TOTP secret ; vide = pas encore enrollé.
  String totpSecret;
  bool setupComplete;

  bool get hasPassword => passwordHash.trim().isNotEmpty;
  bool get hasTotp => totpSecret.trim().isNotEmpty;

  factory SecurityState.fromJson(Map<String, dynamic> json) {
    return SecurityState(
      adminUser: (json['adminUser'] as String? ?? 'admin').trim().isEmpty
          ? 'admin'
          : (json['adminUser'] as String).trim(),
      passwordHash: json['passwordHash'] as String? ?? '',
      totpSecret: json['totpSecret'] as String? ?? '',
      setupComplete: json['setupComplete'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'adminUser': adminUser,
        'passwordHash': passwordHash,
        'totpSecret': totpSecret,
        'setupComplete': setupComplete,
      };

  SecurityState copyWith({
    String? adminUser,
    String? passwordHash,
    String? totpSecret,
    bool? setupComplete,
    bool clearTotp = false,
  }) {
    return SecurityState(
      adminUser: adminUser ?? this.adminUser,
      passwordHash: passwordHash ?? this.passwordHash,
      totpSecret: clearTotp ? '' : (totpSecret ?? this.totpSecret),
      setupComplete: setupComplete ?? this.setupComplete,
    );
  }
}

/// Auth admin + TOTP, stockés chiffrés (`security.enc`).
class SecurityStore {
  SecurityStore(this._crypto);

  final SecretCrypto _crypto;
  SecurityState _state = SecurityState();

  SecurityState get state => _state;

  static File runtimeFile() {
    final fromEnv = Platform.environment['SALON_SECURITY'];
    if (fromEnv != null && fromEnv.isNotEmpty) return File(fromEnv);
    final home = Platform.environment['HOME'];
    if (home != null && home.isNotEmpty) {
      return File('$home/security.enc');
    }
    final cfg = Platform.environment['SALON_CONFIG'];
    if (cfg != null && cfg.isNotEmpty) {
      return File('${File(cfg).parent.path}/security.enc');
    }
    return File('${Directory.current.path}/security.enc');
  }

  Future<void> load() async {
    final file = runtimeFile();
    if (await file.exists()) {
      final plain = _crypto.openEnvelope(await file.readAsString());
      _state = SecurityState.fromJson(
        jsonDecode(plain) as Map<String, dynamic>,
      );
      return;
    }
    // Migration depuis env (une seule fois).
    final user =
        (Platform.environment['SALON_ADMIN_USER'] ?? 'admin').trim();
    final pass =
        (Platform.environment['SALON_ADMIN_PASS'] ?? 'changeme').trim();
    _state = SecurityState(
      adminUser: user.isEmpty ? 'admin' : user,
      passwordHash: PasswordHasher.hash(pass.isEmpty ? 'changeme' : pass),
      totpSecret: '',
      setupComplete: false,
    );
    await save();
  }

  Future<void> save() async {
    final file = runtimeFile();
    await file.parent.create(recursive: true);
    final sealed = _crypto.seal(jsonEncode(_state.toJson()));
    await file.writeAsString('$sealed\n', flush: true);
    try {
      await Process.run('chmod', ['600', file.path]);
    } catch (_) {}
  }

  Future<void> replace(SecurityState next) async {
    _state = next;
    await save();
  }

  bool verifyPassword(String user, String pass) {
    if (user.trim() != _state.adminUser) return false;
    if (!_state.hasPassword) return false;
    return PasswordHasher.verify(pass, _state.passwordHash);
  }
}
