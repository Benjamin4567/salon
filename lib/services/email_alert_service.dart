import 'package:mailer/mailer.dart';
import 'package:mailer/smtp_server.dart';

import '../models.dart';
import 'adguard_health_service.dart';

/// Envoie des alertes AdGuard par e-mail (SMTP).
class EmailAlertService {
  EmailAlertService(this.config);

  AppConfig config;

  void updateConfig(AppConfig next) => config = next;

  String? _lastSentKey;
  DateTime? _lastSentAt;

  bool get configured {
    final to = config.alertEmail.trim();
    final host = config.smtpHost.trim();
    return to.isNotEmpty && host.isNotEmpty;
  }

  /// Envoie si l’état d’alerte change (anti-spam ~5 min pour la même clé).
  Future<void> maybeNotifyAdGuard({
    required AdGuardAlertKind kind,
    required AdGuardHealth health,
  }) async {
    if (!configured) return;
    if (kind == AdGuardAlertKind.none) {
      _lastSentKey = null;
      return;
    }
    if (kind == AdGuardAlertKind.down && !config.emailOnAdguardDown) return;
    if (kind == AdGuardAlertKind.protectionOff &&
        !config.emailOnProtectionOff) {
      return;
    }

    final key = '$kind|${health.detail}';
    final now = DateTime.now();
    if (_lastSentKey == key &&
        _lastSentAt != null &&
        now.difference(_lastSentAt!) < const Duration(minutes: 5)) {
      return;
    }

    final subject = kind == AdGuardAlertKind.down
        ? '[Salon] AdGuard hors ligne'
        : '[Salon] Protection AdGuard désactivée';
    final body = StringBuffer()
      ..writeln(
        kind == AdGuardAlertKind.down
            ? 'Un DNS AdGuard (primaire et/ou secondaire) ne répond plus.'
            : 'La protection AdGuard est désactivée sur au moins un serveur.',
      )
      ..writeln()
      ..writeln(health.detail)
      ..writeln()
      ..writeln('Heure: ${now.toIso8601String()}');

    try {
      await _send(subject: subject, text: body.toString());
      _lastSentKey = key;
      _lastSentAt = now;
    } catch (_) {
      // Ne bloque pas le mural si SMTP échoue.
    }
  }

  Future<void> _send({required String subject, required String text}) async {
    final host = config.smtpHost.trim();
    final port = config.smtpPort.clamp(1, 65535);
    final user = config.smtpUser.trim();
    final pass = config.smtpPassword;
    final from = config.smtpFrom.trim().isNotEmpty
        ? config.smtpFrom.trim()
        : (user.isNotEmpty ? user : 'salon@$host');
    final to = config.alertEmail.trim();

    final SmtpServer server;
    if (user.isNotEmpty) {
      server = SmtpServer(
        host,
        port: port,
        username: user,
        password: pass,
        allowInsecure: port == 25,
        ignoreBadCertificate: false,
      );
    } else {
      server = SmtpServer(
        host,
        port: port,
        allowInsecure: true,
        ignoreBadCertificate: true,
      );
    }

    final message = Message()
      ..from = Address(from, 'Salon')
      ..recipients.add(to)
      ..subject = subject
      ..text = text;

    await send(message, server);
  }
}
