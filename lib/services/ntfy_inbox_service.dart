import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../models.dart';
import 'salon_notify.dart';

/// Écoute le topic ntfy (flux JSON) et pousse les messages vers le mural.
class NtfyInboxService {
  NtfyInboxService({
    required this.onMessage,
  });

  final void Function(SalonNotification notification) onMessage;

  AppConfig? _config;
  HttpClient? _client;
  bool _running = false;
  bool _stopping = false;
  int _backoffSec = 2;
  final Set<String> _seenIds = {};
  final Map<String, DateTime> _suppressUntil = {};

  void updateConfig(AppConfig config) {
    final prev = _config;
    _config = config;
    final topic = config.ntfyTopic.trim();
    final enabled = config.ntfyListen && topic.isNotEmpty;
    if (!enabled) {
      unawaited(stop());
      return;
    }
    final same = prev != null &&
        prev.ntfyServer == config.ntfyServer &&
        prev.ntfyTopic == config.ntfyTopic &&
        prev.ntfyToken == config.ntfyToken &&
        prev.ntfyListen == config.ntfyListen;
    if (same && _running) return;
    unawaited(restart());
  }

  /// Ignore un titre récemment envoyé par le mural (évite l’écho ntfy).
  void suppressTitle(String title, {Duration forDuration = const Duration(seconds: 20)}) {
    final key = title.trim().toLowerCase();
    if (key.isEmpty) return;
    _suppressUntil[key] = DateTime.now().add(forDuration);
  }

  Future<void> start() async {
    if (_running) return;
    _stopping = false;
    _running = true;
    _backoffSec = 2;
    unawaited(_loop());
  }

  Future<void> stop() async {
    _stopping = true;
    _running = false;
    _client?.close(force: true);
    _client = null;
  }

  Future<void> restart() async {
    await stop();
    await start();
  }

  Future<void> _loop() async {
    while (_running && !_stopping) {
      final cfg = _config;
      final topic = cfg?.ntfyTopic.trim() ?? '';
      if (cfg == null || !cfg.ntfyListen || topic.isEmpty) {
        _running = false;
        return;
      }
      try {
        await _listenOnce(cfg, topic);
        _backoffSec = 2;
      } catch (e) {
        if (_stopping || !_running) return;
        debugPrintNtfy('Inbox ntfy: $e — retry ${_backoffSec}s');
        await Future<void>.delayed(Duration(seconds: _backoffSec));
        _backoffSec = (_backoffSec * 2).clamp(2, 60);
      }
    }
  }

  Future<void> _listenOnce(AppConfig cfg, String topic) async {
    final base = cfg.ntfyServer.trim().isEmpty
        ? 'https://ntfy.sh'
        : cfg.ntfyServer.trim().replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.parse('$base/${Uri.encodeComponent(topic)}/json')
        .replace(queryParameters: {'since': 'now'});

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    _client = client;
    final req = await client.getUrl(uri);
    req.headers.set(HttpHeaders.acceptHeader, 'application/x-ndjson');
    final token = cfg.ntfyToken.trim();
    if (token.isNotEmpty) {
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    }
    final res = await req.close().timeout(const Duration(seconds: 25));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final body = await res.transform(utf8.decoder).join();
      throw StateError('ntfy listen HTTP ${res.statusCode}: ${body.trim()}');
    }

    await for (final line in res
        .transform(utf8.decoder)
        .transform(const LineSplitter())) {
      if (_stopping || !_running) break;
      final trimmed = line.trim();
      if (trimmed.isEmpty) continue;
      try {
        final map = jsonDecode(trimmed) as Map<String, dynamic>;
        final event = '${map['event'] ?? 'message'}';
        if (event != 'message') continue;
        final id = '${map['id'] ?? ''}';
        if (id.isNotEmpty) {
          if (_seenIds.contains(id)) continue;
          _seenIds.add(id);
          if (_seenIds.length > 80) {
            _seenIds.remove(_seenIds.first);
          }
        }
        final n = SalonNotification.fromJson(map);
        final suppressAt = _suppressUntil[n.title.toLowerCase()];
        if (suppressAt != null && DateTime.now().isBefore(suppressAt)) {
          continue;
        }
        onMessage(n);
      } catch (_) {
        // Ligne keepalive / JSON partiel — ignore.
      }
    }
  }
}

void debugPrintNtfy(String msg) {
  // ignore: avoid_print
  print(msg);
}
