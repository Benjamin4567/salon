import 'package:mailer/mailer.dart';
import 'package:mailer/smtp_server.dart';

import '../models.dart';

/// Envoie des alertes par e-mail (SMTP).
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

  /// Envoie une alerte générique par e-mail (anti-spam ~5 min pour la même clé).
  Future<void> notify({
    required String key,
    required String subject,
    required String text,
  }) async {
    if (!configured) return;
    final now = DateTime.now();
    if (_lastSentKey == key &&
        _lastSentAt != null &&
        now.difference(_lastSentAt!) < const Duration(minutes: 5)) {
      return;
    }
    try {
      await _send(subject: subject, text: text);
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
