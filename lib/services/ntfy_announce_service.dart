import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models.dart';

/// Envoie des annonces maison via ntfy (push téléphone).
class NtfyAnnounceService {
  NtfyAnnounceService(this.config);

  AppConfig config;

  void updateConfig(AppConfig next) => config = next;

  bool get configured => config.ntfyConfigured;

  DateTime? _lastSentAt;
  String? _lastSentKey;

  /// Anti-spam ~10 s pour le même message.
  bool get isCoolingDown {
    final last = _lastSentAt;
    if (last == null) return false;
    return DateTime.now().difference(last) < const Duration(seconds: 10);
  }

  Future<void> sendPreset(AnnouncementPreset preset) {
    return send(
      title: preset.title,
      body: preset.body,
      key: preset.id,
      tags: preset.icon,
    );
  }

  Future<void> send({
    required String title,
    required String body,
    String? key,
    String? tags,
  }) async {
    final topic = config.ntfyTopic.trim();
    if (topic.isEmpty) {
      throw StateError('Topic ntfy non configuré (portail → Annonces)');
    }
    final k = key ?? title;
    final now = DateTime.now();
    if (_lastSentKey == k &&
        _lastSentAt != null &&
        now.difference(_lastSentAt!) < const Duration(seconds: 10)) {
      throw StateError('Patiente ~10 s avant de renvoyer la même annonce');
    }

    final base = config.ntfyServer.trim().isEmpty
        ? 'https://ntfy.sh'
        : config.ntfyServer.trim().replaceAll(RegExp(r'/+$'), '');
    // JSON API : titres Unicode OK (les headers HTTP refusent « — », accents…).
    final uri = Uri.parse(base);
    final payload = <String, dynamic>{
      'topic': topic,
      'title': title,
      'message': body,
      'priority': 4,
    };
    if (tags != null && tags.trim().isNotEmpty) {
      payload['tags'] = [tags.trim()];
    }

    final headers = <String, String>{
      'Content-Type': 'application/json; charset=utf-8',
    };
    final token = config.ntfyToken.trim();
    if (token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    final response = await http
        .post(
          uri,
          headers: headers,
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 12));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        'ntfy HTTP ${response.statusCode}: ${response.body.trim()}',
      );
    }
    _lastSentKey = k;
    _lastSentAt = now;
  }
}
