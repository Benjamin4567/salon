import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;

import '../models.dart';
import 'app_version.dart';
import 'brief_store.dart';
import 'config_controller.dart';
import 'nest_music_service.dart';
import 'ntfy_announce_service.dart';
import 'ota_update_service.dart';
import 'climate_history_store.dart';
import 'heating_report_service.dart';
import 'password_hasher.dart';
import 'qr_svg.dart';
import 'runtime_controller.dart';
import 'ldap_auth_service.dart';
import 'security_store.dart';
import 'totp.dart';
import 'tuya_local_service.dart';
import 'tuya_service.dart';
import 'service_monitor.dart';
import 'wallpaper_store.dart';
import 'wifi_service.dart';

/// Session portail (Active Directory). Expire après 1 h d’inactivité.
class PortalSession {
  PortalSession({
    required this.user,
    required this.role,
    required this.source,
    required this.expires,
    this.displayName = '',
    DateTime? lastActivity,
  }) : lastActivity = lastActivity ?? DateTime.now();

  final String user;
  final String role; // admin | viewer
  final String source; // local | ad
  final DateTime expires;
  final String displayName;
  final DateTime lastActivity;

  bool get isAdmin => role == 'admin';

  PortalSession touched(Duration idleTtl) {
    final now = DateTime.now();
    return PortalSession(
      user: user,
      role: role,
      source: source,
      displayName: displayName,
      lastActivity: now,
      expires: now.add(idleTtl),
    );
  }

  Map<String, dynamic> toJson() => {
        'user': user,
        'role': role,
        'source': source,
        'expires': expires.toUtc().toIso8601String(),
        'displayName': displayName,
        'lastActivity': lastActivity.toUtc().toIso8601String(),
      };

  static PortalSession? fromJson(String token, Map<String, dynamic> json) {
    final exp = DateTime.tryParse('${json['expires'] ?? ''}');
    if (exp == null) return null;
    final user = (json['user'] as String? ?? '').trim();
    if (user.isEmpty) return null;
    final last = DateTime.tryParse('${json['lastActivity'] ?? ''}') ?? exp;
    return PortalSession(
      user: user,
      role: (json['role'] as String? ?? 'viewer').trim() == 'admin'
          ? 'admin'
          : 'viewer',
      source: (json['source'] as String? ?? 'local').trim(),
      expires: exp,
      displayName: (json['displayName'] as String? ?? user).trim(),
      lastActivity: last,
    );
  }
}

/// Petit site de réglages sur le LAN (ex. http://salon.local:8080).
class AdminServer {
  AdminServer(
    this.controller, {
    required this.security,
    RuntimeController? runtime,
    int? port,
    WifiService? wifi,
    LdapAuthService? ldap,
  })  : runtime = runtime ?? RuntimeController(),
        port = port ??
            int.tryParse(
              Platform.environment['SALON_ADMIN_PORT'] ?? '',
            ) ??
            8080,
        wifi = wifi ?? WifiService(),
        ldap = ldap ?? LdapAuthService();

  final ConfigController controller;
  final SecurityStore security;
  final RuntimeController runtime;
  final WifiService wifi;
  final LdapAuthService ldap;
  final int port;

  HttpServer? _server;
  String? _cachedPortalHtml;
  NtfyAnnounceService? _ntfy;

  NtfyAnnounceService get _announce {
    final svc = _ntfy ??= NtfyAnnounceService(controller.config);
    svc.updateConfig(controller.config);
    return svc;
  }

  static const _sessionCookie = 'salon_session';
  /// Comme Scan to mail : 1 h sans activité → déconnexion.
  static const _sessionTtl = Duration(hours: 1);
  static const _mfaPendingTtl = Duration(minutes: 5);

  static const _fsAllowedRoots = <String>[
    '/home/salon',
    '/var/lib/salon',
    '/opt/salon',
    '/tmp',
  ];

  static const _fsDeniedNameFragments = <String>[
    'master.key',
    'sessions.json',
    'ldap.env',
    '.enc',
  ];

  Future<String> _portalHtml() async {
    return _cachedPortalHtml ??=
        await rootBundle.loadString('assets/admin/portal.html');
  }

  /// Personnalise le HTML selon le rôle (évite le flash admin → lecture seule).
  Future<String> _portalHtmlFor(HttpRequest request) async {
    final raw = await _portalHtml();
    final canWrite = _canWrite(request);
    final role = _connectedRole(request) ?? 'viewer';
    final bodyClass = canWrite ? '' : 'readonly';
    final label = (_connectedPortalUser(request) ?? '').trim();
    final safeLabel = label.isEmpty
        ? '…'
        : label
            .replaceAll('&', '&amp;')
            .replaceAll('<', '&lt;')
            .replaceAll('>', '&gt;')
            .replaceAll('"', '&quot;');
    var html = raw.replaceFirst(
      RegExp(r'<body\b[^>]*>'),
      bodyClass.isEmpty
          ? '<body data-role="$role">'
          : '<body class="$bodyClass" data-role="$role">',
    );
    html = html.replaceFirst(
      RegExp(r'<div id="headerUserLabel">[^<]*</div>'),
      '<div id="headerUserLabel">$safeLabel</div>',
    );
    html = html.replaceFirst(
      'window.__canWrite = false;',
      'window.__canWrite = ${canWrite ? 'true' : 'false'};',
    );
    // Rôle déjà connu côté serveur → pas d’état « en attente ».
    html = html.replaceFirst(
      "document.body.classList.add('readonly');",
      canWrite
          ? "document.body.classList.remove('readonly','auth-pending');"
          : "document.body.classList.add('readonly');document.body.classList.remove('auth-pending');",
    );
    return html;
  }

  final Map<String, PortalSession> _sessions = {};
  final Map<String, _MfaPending> _mfaPending = {};
  final Map<String, List<DateTime>> _loginFails = {};
  String? _totpSetupDraft;
  final Random _rng = Random.secure();

  /// Port public du callback Spotify (tunnel PC → Pi).
  /// Toujours 8080 : Spotify Dashboard + spotify-connect.ps1.
  /// (L’app écoute souvent 18080 derrière nginx — ne pas coller $port ici.)
  static const _spotifyCallbackPort = 8080;

  /// Spotify n'accepte le HTTP que pour 127.0.0.1 / localhost (pas l'IP LAN).
  String get _spotifyRedirectUri =>
      'http://127.0.0.1:$_spotifyCallbackPort/api/spotify/callback';

  String get _spotifyBrowserOrigin =>
      'http://127.0.0.1:$_spotifyCallbackPort';

  Future<void> start() async {
    if (_server != null) return;
    await loadPersistedSessions();
    // Écoute loopback uniquement — nginx (:8080) proxy vers ici.
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
    _server = server;
    server.listen(_handle);
  }

  Future<void> stop() async {
    await _server?.close(force: true);
    _server = null;
  }

  void _cors(HttpRequest request) {
    // Pas de CORS large : le portail et les apps utilisent same-origin / Basic.
    request.response.headers
      ..set('Access-Control-Allow-Methods', 'GET, PUT, POST, DELETE, OPTIONS')
      ..set(
        'Access-Control-Allow-Headers',
        'Content-Type, Authorization, x-filename, X-Filename',
      )
      ..set('X-Content-Type-Options', 'nosniff')
      ..set('Referrer-Policy', 'no-referrer')
      ..set('Cache-Control', 'no-store');
  }

  /// IP client réelle derrière nginx (sinon peer TCP).
  String _clientIp(HttpRequest request) {
    final peer = request.connectionInfo?.remoteAddress;
    final peerIsLoopback = peer?.isLoopback == true;
    if (peerIsLoopback) {
      final realIp = (request.headers.value('x-real-ip') ?? '').trim();
      if (realIp.isNotEmpty) return realIp;
      final xff = (request.headers.value('x-forwarded-for') ?? '').trim();
      if (xff.isNotEmpty) {
        // Premier hop = client d’origine (nginx ajoute à la fin).
        return xff.split(',').first.trim();
      }
    }
    return peer?.address ?? 'unknown';
  }

  bool _rateLimited(HttpRequest request) {
    final ip = _clientIp(request);
    final now = DateTime.now();
    final list = (_loginFails[ip] ?? [])
        .where((t) => now.difference(t) < const Duration(minutes: 5))
        .toList();
    _loginFails[ip] = list;
    return list.length >= 5;
  }

  void _recordLoginFail(HttpRequest request) {
    final ip = _clientIp(request);
    final list = _loginFails[ip] ?? [];
    list.add(DateTime.now());
    _loginFails[ip] = list;
  }

  void _clearLoginFails(HttpRequest request) {
    _loginFails.remove(_clientIp(request));
  }

  String? _sessionToken(HttpRequest request) {
    for (final c in request.cookies) {
      if (c.name == _sessionCookie) {
        final v = c.value.trim();
        return v.isEmpty ? null : v;
      }
    }
    return null;
  }

  PortalSession? _sessionOf(HttpRequest request, {bool touch = false}) {
    final token = _sessionToken(request);
    if (token == null) return null;
    final session = _sessions[token];
    if (session == null) return null;
    final now = DateTime.now();
    // Idle 1 h (Scan to mail) : lastActivity OU expires.
    final idleDeadline = session.lastActivity.add(_sessionTtl);
    if (now.isAfter(session.expires) || now.isAfter(idleDeadline)) {
      _sessions.remove(token);
      unawaited(_persistSessions());
      return null;
    }
    if (!touch) return session;
    final refreshed = session.touched(_sessionTtl);
    _sessions[token] = refreshed;
    _setSessionCookie(request, token);
    // Persistance allégée : au plus toutes les ~2 min.
    if (now.difference(session.lastActivity) > const Duration(minutes: 2)) {
      unawaited(_persistSessions());
    }
    return refreshed;
  }

  bool _hasValidSession(HttpRequest request) => _sessionOf(request) != null;

  /// Portail 100 % AD (groupe « salon ») — plus de setup local / MFA.
  bool get _adOnly => LdapAuthService.enabled;

  bool _authorized(HttpRequest request) =>
      _hasValidSession(request) || _isTrustedLocal(request);

  /// Admin = Domain Admins (ou loopback HA/scripts locaux).
  bool _canWrite(HttpRequest request) {
    final session = _sessionOf(request);
    // Session viewer : jamais d’écriture, même depuis le Pi.
    if (session != null) return session.isAdmin;
    // Sans session : seul le loopback local (HA / scripts) peut écrire.
    return _isTrustedLocal(request);
  }

  /// Basic Auth → vérif AD (groupe salon), mint session courte.
  Future<bool> _tryBasicAdAuth(HttpRequest request) async {
    if (_sessionOf(request) != null || _isTrustedLocal(request)) return true;
    final header = request.headers.value(HttpHeaders.authorizationHeader);
    if (header == null || !header.startsWith('Basic ')) return false;
    try {
      final decoded = utf8.decode(base64.decode(header.substring(6).trim()));
      final sep = decoded.indexOf(':');
      if (sep < 0) return false;
      final user = decoded.substring(0, sep);
      final pass = decoded.substring(sep + 1);
      final ad = await ldap.authenticate(user, pass);
      if (!ad.ok) return false;
      final token = _mintSession(
        user: ad.username,
        role: ad.role,
        source: 'ad',
        displayName: ad.displayName,
        ttl: _sessionTtl,
      );
      // Cookie pour les requêtes suivantes du client.
      _setSessionCookie(request, token);
      return true;
    } catch (_) {
      return false;
    }
  }

  void _forbiddenWrite(HttpRequest request) {
    request.response
      ..statusCode = HttpStatus.forbidden
      ..headers.contentType = ContentType.json
      ..write(
        jsonEncode({
          'ok': false,
          'error': 'Lecture seule — compte AD non admin',
          'role': 'viewer',
        }),
      )
      ..close();
  }

  /// Utilisateur portail connecté (session, Basic local, ou proxy).
  String? _connectedPortalUser(HttpRequest request) {
    final session = _sessionOf(request);
    if (session != null) {
      return session.displayName.isNotEmpty ? session.displayName : session.user;
    }
    final proxyUser = request.headers.value('x-remote-user')?.trim();
    if (proxyUser != null && proxyUser.isNotEmpty) return proxyUser;

    final header = request.headers.value(HttpHeaders.authorizationHeader);
    if (header == null || !header.startsWith('Basic ')) return null;
    try {
      final decoded = utf8.decode(base64.decode(header.substring(6).trim()));
      final sep = decoded.indexOf(':');
      if (sep < 0) return null;
      final user = decoded.substring(0, sep).trim();
      return user.isEmpty ? null : user;
    } catch (_) {
      return null;
    }
  }

  String? _connectedRole(HttpRequest request) {
    final session = _sessionOf(request);
    if (session != null) return session.role;
    if (_isTrustedLocal(request)) return 'admin';
    return null;
  }

  /// Scripts HA sur le Pi uniquement (loopback).
  /// Derrière nginx : X-Forwarded-For / X-Real-IP → jamais trusted.
  /// Plus de confiance automatique du subnet Docker 172.16–31.
  bool _isTrustedLocal(HttpRequest request) {
    final forwarded = (request.headers.value('x-forwarded-for') ?? '').trim();
    if (forwarded.isNotEmpty) return false;
    final realIp = (request.headers.value('x-real-ip') ?? '').trim();
    if (realIp.isNotEmpty && realIp != '127.0.0.1' && realIp != '::1') {
      return false;
    }
    final ip = request.connectionInfo?.remoteAddress;
    return ip != null && ip.isLoopback;
  }

  File _sessionsFile() {
    final sec = SecurityStore.runtimeFile();
    return File('${sec.parent.path}/sessions.json');
  }

  Future<void> loadPersistedSessions() async {
    try {
      final file = _sessionsFile();
      if (!await file.exists()) return;
      final map = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      final now = DateTime.now();
      for (final e in map.entries) {
        // Ancien format : token → ISO date
        if (e.value is String) {
          final exp = DateTime.tryParse('${e.value}');
          if (exp != null && exp.isAfter(now)) {
            _sessions[e.key] = PortalSession(
              user: security.state.adminUser,
              role: 'admin',
              source: 'local',
              expires: exp,
              displayName: security.state.adminUser,
            );
          }
          continue;
        }
        if (e.value is Map) {
          final session = PortalSession.fromJson(
            e.key,
            Map<String, dynamic>.from(e.value as Map),
          );
          if (session != null && session.expires.isAfter(now)) {
            _sessions[e.key] = session;
          }
        }
      }
    } catch (_) {}
  }

  Future<void> _persistSessions() async {
    try {
      final now = DateTime.now();
      _sessions.removeWhere((_, s) => now.isAfter(s.expires));
      final file = _sessionsFile();
      await file.parent.create(recursive: true);
      final payload = <String, dynamic>{
        for (final e in _sessions.entries)
          if (e.value.expires.isAfter(now)) e.key: e.value.toJson(),
      };
      await file.writeAsString('${jsonEncode(payload)}\n', flush: true);
      try {
        await Process.run('chmod', ['600', file.path]);
      } catch (_) {}
    } catch (_) {}
  }

  String _mintSession({
    required String user,
    required String role,
    required String source,
    String? displayName,
    Duration? ttl,
  }) {
    final lifetime = ttl ?? _sessionTtl;
    final bytes = List<int>.generate(24, (_) => _rng.nextInt(256));
    final token = base64Url.encode(bytes);
    _sessions[token] = PortalSession(
      user: user,
      role: role == 'admin' ? 'admin' : 'viewer',
      source: source,
      expires: DateTime.now().add(lifetime),
      displayName: (displayName ?? user).trim(),
    );
    unawaited(_persistSessions());
    return token;
  }

  // ignore: unused_element — conservé si on réactive un flux MFA local
  String _mintMfaPending(String user) {
    final bytes = List<int>.generate(18, (_) => _rng.nextInt(256));
    final token = base64Url.encode(bytes);
    _mfaPending[token] = _MfaPending(
      user: user,
      expires: DateTime.now().add(_mfaPendingTtl),
    );
    return token;
  }

  void _setSessionCookie(
    HttpRequest request,
    String token, {
    Duration? ttl,
  }) {
    final lifetime = ttl ?? _sessionTtl;
    request.response.cookies.add(
      Cookie(_sessionCookie, token)
        ..httpOnly = true
        ..path = '/'
        ..sameSite = SameSite.lax
        ..maxAge = lifetime.inSeconds,
    );
  }

  void _clearSessionCookie(HttpRequest request) {
    request.response.cookies.add(
      Cookie(_sessionCookie, '')
        ..httpOnly = true
        ..path = '/'
        ..sameSite = SameSite.strict
        ..maxAge = 0,
    );
  }

  bool _wantsHtml(HttpRequest request) {
    final path = request.uri.path;
    if (path == '/' ||
        path == '/index.html' ||
        path == '/login' ||
        path == '/login/mfa' ||
        path == '/setup') {
      return true;
    }
    final accept = request.headers.value(HttpHeaders.acceptHeader) ?? '';
    return accept.contains('text/html');
  }

  void _unauthorized(HttpRequest request) {
    if (request.method == 'GET' && _wantsHtml(request)) {
      final dest = (!_adOnly && !security.state.setupComplete) ? '/setup' : '/login';
      request.response
        ..statusCode = HttpStatus.found
        ..headers.set(HttpHeaders.locationHeader, dest)
        ..close();
      return;
    }
    request.response
      ..statusCode = HttpStatus.unauthorized
      ..headers.contentType = ContentType.json
      ..write(jsonEncode({'ok': false, 'error': 'Authentification requise'}))
      ..close();
  }

  Future<void> _handleLoginPost(HttpRequest request) async {
    if (_rateLimited(request)) {
      request.response
        ..statusCode = HttpStatus.tooManyRequests
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({
          'ok': false,
          'error': 'Trop de tentatives — réessaie dans 5 minutes',
        }))
        ..close();
      return;
    }
    final raw = await utf8.decoder.bind(request).join();
    var user = '';
    var pass = '';
    final ct = request.headers.contentType?.mimeType ?? '';
    final wantsJson = ct.contains('json');
    if (wantsJson) {
      final map = jsonDecode(raw.isEmpty ? '{}' : raw) as Map<String, dynamic>;
      user = (map['username'] ?? map['user'] ?? '').toString().trim();
      pass = (map['password'] ?? map['pass'] ?? '').toString();
    } else {
      final params = Uri.splitQueryString(raw, encoding: utf8);
      user = (params['username'] ?? params['user'] ?? '').trim();
      pass = params['password'] ?? params['pass'] ?? '';
    }

    // Auth Active Directory uniquement (groupe « salon »).
    final ad = await ldap.authenticate(user, pass);
    if (ad.ok) {
      _clearLoginFails(request);
      final token = _mintSession(
        user: ad.username,
        role: ad.role,
        source: 'ad',
        displayName: ad.displayName,
      );
      _setSessionCookie(request, token);
      if (wantsJson) {
        _json(request, {
          'ok': true,
          'role': ad.role,
          'source': 'ad',
          'displayName': ad.displayName,
        });
        return;
      }
      request.response
        ..statusCode = HttpStatus.found
        ..headers.set(HttpHeaders.locationHeader, '/')
        ..close();
      return;
    }

    _recordLoginFail(request);
    if (wantsJson) {
      request.response
        ..statusCode = HttpStatus.unauthorized
        ..headers.contentType = ContentType.json
        ..write(
          jsonEncode({
            'ok': false,
            'error': 'Identifiants incorrects',
          }),
        )
        ..close();
      return;
    }
    request.response
      ..statusCode = HttpStatus.found
      ..headers.set(HttpHeaders.locationHeader, '/login?e=1')
      ..close();
  }

  Future<void> _handleMfaPost(HttpRequest request) async {
    if (_rateLimited(request)) {
      request.response
        ..statusCode = HttpStatus.tooManyRequests
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({
          'ok': false,
          'error': 'Trop de tentatives — réessaie dans 5 minutes',
        }))
        ..close();
      return;
    }
    final raw = await utf8.decoder.bind(request).join();
    final ct = request.headers.contentType?.mimeType ?? '';
    final wantsJson = ct.contains('json');
    String mfaToken = '';
    String code = '';
    if (wantsJson) {
      final map = jsonDecode(raw.isEmpty ? '{}' : raw) as Map<String, dynamic>;
      mfaToken = (map['mfaToken'] ?? map['t'] ?? '').toString();
      code = (map['code'] ?? map['totp'] ?? '').toString();
    } else {
      final params = Uri.splitQueryString(raw, encoding: utf8);
      mfaToken = params['mfaToken'] ?? params['t'] ?? '';
      code = params['code'] ?? params['totp'] ?? '';
    }

    final pending = _mfaPending[mfaToken];
    if (pending == null || DateTime.now().isAfter(pending.expires)) {
      _mfaPending.remove(mfaToken);
      _recordLoginFail(request);
      if (wantsJson) {
        request.response
          ..statusCode = HttpStatus.unauthorized
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'ok': false, 'error': 'Session MFA expirée'}))
          ..close();
        return;
      }
      request.response
        ..statusCode = HttpStatus.found
        ..headers.set(HttpHeaders.locationHeader, '/login?e=1')
        ..close();
      return;
    }

    if (!Totp.verify(security.state.totpSecret, code)) {
      _recordLoginFail(request);
      if (wantsJson) {
        request.response
          ..statusCode = HttpStatus.unauthorized
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'ok': false, 'error': 'Code incorrect'}))
          ..close();
        return;
      }
      request.response
        ..statusCode = HttpStatus.found
        ..headers.set(
          HttpHeaders.locationHeader,
          '/login/mfa?t=$mfaToken&e=1',
        )
        ..close();
      return;
    }

    _mfaPending.remove(mfaToken);
    _clearLoginFails(request);
    // Plus de « se souvenir 30 jours » — idle 1 h comme le login AD.
    final token = _mintSession(
      user: pending.user,
      role: 'admin',
      source: 'local',
      displayName: pending.user,
      ttl: _sessionTtl,
    );
    _setSessionCookie(request, token);
    if (wantsJson) {
      _json(request, {
        'ok': true,
        'remember': false,
        'sessionHours': 1,
        'role': 'admin',
        'source': 'local',
      });
      return;
    }
    request.response
      ..statusCode = HttpStatus.found
      ..headers.set(HttpHeaders.locationHeader, '/')
      ..close();
  }

  Future<void> _handle(HttpRequest request) async {
    try {
      _cors(request);
      if (request.method == 'OPTIONS') {
        request.response
          ..statusCode = HttpStatus.noContent
          ..close();
        return;
      }

      final path = request.uri.path;

      if (request.method == 'GET' && path == '/login') {
        if (!_adOnly && !security.state.setupComplete) {
          request.response
            ..statusCode = HttpStatus.found
            ..headers.set(HttpHeaders.locationHeader, '/setup')
            ..close();
          return;
        }
        final err = request.uri.queryParameters['e'] == '1';
        _html(request, _loginHtml(error: err));
        return;
      }
      if (request.method == 'GET' && path == '/login/mfa') {
        if (_adOnly) {
          request.response
            ..statusCode = HttpStatus.found
            ..headers.set(HttpHeaders.locationHeader, '/login')
            ..close();
          return;
        }
        final t = request.uri.queryParameters['t'] ?? '';
        final err = request.uri.queryParameters['e'] == '1';
        _html(request, _mfaHtml(mfaToken: t, error: err));
        return;
      }
      if (request.method == 'POST' && path == '/login') {
        await _handleLoginPost(request);
        return;
      }
      if (request.method == 'POST' && path == '/login/mfa') {
        if (_adOnly) {
          _unauthorized(request);
          return;
        }
        await _handleMfaPost(request);
        return;
      }
      if (request.method == 'GET' && path == '/setup') {
        if (_adOnly) {
          request.response
            ..statusCode = HttpStatus.found
            ..headers.set(HttpHeaders.locationHeader, '/login')
            ..close();
          return;
        }
        if (security.state.setupComplete && !_authorized(request)) {
          _unauthorized(request);
          return;
        }
        _html(request, _setupHtml());
        return;
      }
      if (request.method == 'POST' && path == '/logout') {
        final token = _sessionToken(request);
        if (token != null) _sessions.remove(token);
        unawaited(_persistSessions());
        _clearSessionCookie(request);
        request.response
          ..statusCode = HttpStatus.found
          ..headers.set(HttpHeaders.locationHeader, '/login')
          ..close();
        return;
      }
      if (request.method == 'GET' && path == '/logout') {
        final token = _sessionToken(request);
        if (token != null) _sessions.remove(token);
        unawaited(_persistSessions());
        _clearSessionCookie(request);
        request.response
          ..statusCode = HttpStatus.found
          ..headers.set(HttpHeaders.locationHeader, '/login')
          ..close();
        return;
      }

      // Spotify callback ; docker local ; setup MFA initial (legacy).
      // LAN : session AD (groupe salon) obligatoire.
      final skipAuth = path == '/api/spotify/callback' ||
          _isTrustedLocal(request) ||
          (!_adOnly &&
              !security.state.setupComplete &&
              _isSecurityPath(path));
      if (!skipAuth && !_authorized(request)) {
        if (await _tryBasicAdAuth(request)) {
          // Basic AD OK → session créée
        } else {
          _unauthorized(request);
          return;
        }
      }

      // Glisse la fenêtre d’inactivité (1 h) sur chaque requête authentifiée.
      if (!skipAuth) {
        _sessionOf(request, touch: true);
      }

      // Explorateur fichiers : admin uniquement (évite fuite secrets / sessions).
      if (path.startsWith('/api/files') && !_canWrite(request)) {
        _forbiddenWrite(request);
        return;
      }

      // Viewers AD : consultation seule (GET). Loopback HA : écriture OK.
      final isMutating = request.method == 'POST' ||
          request.method == 'PUT' ||
          request.method == 'DELETE' ||
          request.method == 'PATCH';
      final writeExempt = path == '/logout' ||
          path.startsWith('/login') ||
          path == '/api/spotify/callback' ||
          (!_adOnly &&
              !security.state.setupComplete &&
              _isSecurityPath(path));
      // Toujours appliquer le garde-fou (même si skipAuth) — seul _canWrite décide.
      if (isMutating && !writeExempt && !_canWrite(request)) {
        _forbiddenWrite(request);
        return;
      }

      // Setup local incomplet (mode sans AD uniquement).
      if (!_adOnly &&
          !security.state.setupComplete &&
          !_isSecurityPath(path) &&
          path != '/' &&
          path != '/index.html' &&
          path != '/setup' &&
          path != '/api/status' &&
          path != '/api/info') {
        if (_wantsHtml(request)) {
          request.response
            ..statusCode = HttpStatus.found
            ..headers.set(HttpHeaders.locationHeader, '/setup')
            ..close();
        } else {
          _json(request, {
            'ok': false,
            'error': 'Setup sécurité requis (mot de passe + TOTP)',
            'needsSetup': true,
          });
        }
        return;
      }

      if (request.method == 'GET' && (path == '/' || path == '/index.html')) {
        if (!_adOnly && !security.state.setupComplete) {
          request.response
            ..statusCode = HttpStatus.found
            ..headers.set(HttpHeaders.locationHeader, '/setup')
            ..close();
          return;
        }
        _html(request, await _portalHtmlFor(request));
        return;
      }

      if (await _handleSecurityApi(request, path)) return;

      if (request.method == 'GET' && path == '/api/config') {
        _json(request, controller.config.toRedactedJson());
        return;
      }
      if (request.method == 'PUT' && path == '/api/config') {
        final body = await utf8.decoder.bind(request).join();
        final map = jsonDecode(body) as Map<String, dynamic>;
        var next = AppConfig.fromJson(map)
            .withPreservedSecrets(controller.config);
        if ((map['presencePlace'] == null ||
                (map['presencePlace'] as String?)?.trim().isEmpty == true) &&
            controller.config.presencePlace.trim().isNotEmpty) {
          next = next.copyWith(
            presencePlace: controller.config.presencePlace,
            presenceUpdatedAt: controller.config.presenceUpdatedAt,
            presenceMode: controller.config.presenceMode,
          );
        } else if (map['presenceMode'] == null) {
          next = next.copyWith(presenceMode: controller.config.presenceMode);
        }
        await controller.replace(next);
        _json(request, {'ok': true, 'config': next.toRedactedJson()});
        return;
      }
      if (request.method == 'GET' && path == '/api/info') {
        await AppVersion.load();
        _json(request, {
          'name': 'Salon',
          'host': Platform.localHostname,
          'port': port,
          'version': AppVersion.label,
          'builtAt': AppVersion.builtAt,
        });
        return;
      }
      if (request.method == 'GET' && path == '/api/climate/history') {
        final hours =
            int.tryParse(request.uri.queryParameters['hours'] ?? '') ?? 24;
        final lookback = Duration(hours: hours.clamp(1, 14 * 24));
        final store = ClimateHistoryStore();
        await store.reloadFromDisk();
        final samples = store.samplesSince(lookback);
        final stats = store.statsFor(lookback);
        final spark = store.sparkline(
          points: hours <= 24 ? 48 : 96,
          lookback: lookback,
        );
        _json(request, {
          'ok': true,
          'hours': hours.clamp(1, 14 * 24),
          'sampleCount': samples.length,
          'min': stats?.min,
          'max': stats?.max,
          'avg': stats?.avg,
          'sparkline': spark,
          'samples': [
            for (final s in samples)
              {
                'at': s.at.toUtc().toIso8601String(),
                'temp': s.temp,
                if (s.humidity != null) 'humidity': s.humidity,
              },
          ],
        });
        return;
      }
      if (request.method == 'GET' && path == '/api/reports/heating/week.json') {
        final summary = await HeatingReportService.buildSummary();
        _json(request, {'ok': true, ...summary.toJson()});
        return;
      }
      if (request.method == 'GET' && path == '/api/reports/heating/week') {
        final bytes = await HeatingReportService.buildPdfBytes();
        request.response.headers.contentType = ContentType('application', 'pdf');
        request.response.headers.set(
          'Content-Disposition',
          'attachment; filename="salon-chauffage-semaine.pdf"',
        );
        request.response.add(bytes);
        await request.response.close();
        return;
      }
      if (request.method == 'GET' && path == '/api/status') {
        _json(request, runtime.toStatusJson());
        return;
      }
      if (request.method == 'POST' && path == '/api/announce') {
        final body = await utf8.decoder.bind(request).join();
        final map = body.isEmpty
            ? <String, dynamic>{}
            : jsonDecode(body) as Map<String, dynamic>;
        try {
          final id = (map['id'] as String? ?? '').trim();
          if (id.isNotEmpty) {
            final presets = controller.config.announcements;
            final match = presets.where((a) => a.id == id);
            if (match.isEmpty) {
              request.response.statusCode = HttpStatus.badRequest;
              _json(request, {'ok': false, 'error': 'Annonce inconnue: $id'});
              return;
            }
            await _announce.sendPreset(match.first);
          } else {
            final title = (map['title'] as String? ?? '').trim();
            final text = (map['body'] as String? ?? '').trim();
            if (title.isEmpty) {
              request.response.statusCode = HttpStatus.badRequest;
              _json(request, {
                'ok': false,
                'error': 'id ou title requis',
              });
              return;
            }
            await _announce.send(
              title: title,
              body: text.isEmpty ? title : text,
            );
          }
          _json(request, {'ok': true});
        } catch (e) {
          request.response.statusCode = HttpStatus.badRequest;
          _json(request, {'ok': false, 'error': '$e'});
        }
        return;
      }
      if (request.method == 'POST' && path == '/api/remote/approve') {
        final body = await utf8.decoder.bind(request).join();
        final map = body.isEmpty
            ? <String, dynamic>{}
            : jsonDecode(body) as Map<String, dynamic>;
        final id = (map['id'] as String? ?? '').trim();
        if (id.isEmpty) {
          request.response.statusCode = HttpStatus.badRequest;
          _json(request, {'ok': false, 'error': 'id manquant'});
          return;
        }
        final ok = runtime.approvePendingAction(id);
        if (!ok) {
          request.response.statusCode = HttpStatus.conflict;
          _json(request, {
            'ok': false,
            'error': 'Demande introuvable ou expirée',
          });
          return;
        }
        _json(request, {'ok': true, 'status': runtime.toStatusJson()});
        return;
      }
      if (request.method == 'POST' && path == '/api/remote/deny') {
        final body = await utf8.decoder.bind(request).join();
        final map = body.isEmpty
            ? <String, dynamic>{}
            : jsonDecode(body) as Map<String, dynamic>;
        final id = (map['id'] as String? ?? '').trim();
        if (id.isEmpty) {
          request.response.statusCode = HttpStatus.badRequest;
          _json(request, {'ok': false, 'error': 'id manquant'});
          return;
        }
        final ok = runtime.denyPendingAction(id);
        if (!ok) {
          request.response.statusCode = HttpStatus.conflict;
          _json(request, {
            'ok': false,
            'error': 'Demande introuvable ou expirée',
          });
          return;
        }
        _json(request, {'ok': true, 'status': runtime.toStatusJson()});
        return;
      }
      if (request.method == 'POST' && path == '/api/presence') {
        final body = await utf8.decoder.bind(request).join();
        final map = body.isEmpty
            ? <String, dynamic>{}
            : jsonDecode(body) as Map<String, dynamic>;
        var mode = (map['mode'] as String? ?? 'live').trim().toLowerCase();
        if (mode != 'live' && mode != 'disabled' && mode != 'fake') {
          mode = 'live';
        }
        var place = (map['place'] as String? ?? '').trim();
        if (mode == 'disabled') {
          place = 'Services de localisation désactivés';
        } else if (place.isEmpty) {
          throw StateError('place manquant');
        }
        final updatedAt = DateTime.now().toUtc().toIso8601String();
        await controller.replace(
          controller.config.copyWith(
            presencePlace: place,
            presenceUpdatedAt: updatedAt,
            presenceMode: mode,
          ),
        );
        runtime.publish(
          presencePlace: place,
          presenceUpdatedAt: updatedAt,
          presenceMode: mode,
        );
        _json(request, {
          'ok': true,
          'place': place,
          'mode': mode,
          'updatedAt': updatedAt,
          'status': runtime.toStatusJson(),
        });
        return;
      }
      if (request.method == 'POST' && path == '/api/screen/brightness') {
        final body = await utf8.decoder.bind(request).join();
        final map = body.isEmpty
            ? <String, dynamic>{}
            : jsonDecode(body) as Map<String, dynamic>;
        final ratio = (map['ratio'] as num?)?.toDouble();
        if (ratio == null) throw StateError('ratio manquant');
        await runtime.setBrightness(ratio);
        _json(request, {'ok': true, 'status': runtime.toStatusJson()});
        return;
      }
      if (request.method == 'POST' && path == '/api/screen/rest') {
        final body = await utf8.decoder.bind(request).join();
        final map = body.isEmpty
            ? <String, dynamic>{}
            : jsonDecode(body) as Map<String, dynamic>;
        await runtime.setResting(map['on'] == true);
        _json(request, {'ok': true, 'status': runtime.toStatusJson()});
        return;
      }
      if (request.method == 'POST' && path == '/api/goal/test') {
        final body = await utf8.decoder.bind(request).join();
        final map = body.isEmpty
            ? <String, dynamic>{}
            : jsonDecode(body) as Map<String, dynamic>;
        final team = (map['team'] as String? ?? 'ls').trim().toLowerCase();
        if (team != 'ls' && team != 'fribourg' && team != 'fri') {
          throw StateError('team invalide (ls | fribourg)');
        }
        final normalized = team == 'fri' ? 'fribourg' : team;
        await runtime.triggerGoal(normalized);
        _json(request, {'ok': true, 'team': normalized});
        return;
      }
      if (request.method == 'GET' && path == '/api/services/status') {
        final mon = ServiceMonitor.instance;
        mon.updateConfig(controller.config);
        _json(request, mon.toJson());
        return;
      }
      if (request.method == 'POST' && path == '/api/services/probe') {
        final mon = ServiceMonitor.instance;
        mon.updateConfig(controller.config);
        final items = await mon.probeAll();
        _json(request, {
          'ok': true,
          'hasDown': mon.hasDown,
          'summary': mon.downSummary,
          'services': items.map((s) => s.toJson()).toList(),
        });
        return;
      }
      if (request.method == 'POST' && path == '/api/services/simulate-down') {
        final body = await utf8.decoder.bind(request).join();
        final map = body.isEmpty
            ? <String, dynamic>{}
            : jsonDecode(body) as Map<String, dynamic>;
        final mon = ServiceMonitor.instance;
        mon.updateConfig(controller.config);
        if (map['clearAll'] == true) {
          mon.clearAllSimulations();
          _json(request, mon.toJson());
          return;
        }
        final id = (map['id'] as String? ?? '').trim();
        if (id.isEmpty) throw StateError('id manquant');
        final down = map['down'] != false;
        mon.setSimulatedDown(id, down);
        _json(request, mon.toJson());
        return;
      }
      if (request.method == 'POST' && path == '/api/notify') {
        final body = await utf8.decoder.bind(request).join();
        final map = body.isEmpty
            ? <String, dynamic>{}
            : jsonDecode(body) as Map<String, dynamic>;
        final title = (map['title'] as String? ?? '').trim();
        if (title.isEmpty) {
          throw StateError('title manquant');
        }
        final text = (map['body'] as String? ??
                map['message'] as String? ??
                '')
            .trim();
        final icon = (map['icon'] as String?)?.trim();
        final priority = (map['priority'] as num?)?.toInt();
        final seconds = (map['seconds'] as num?)?.toInt() ??
            (map['displaySeconds'] as num?)?.toInt() ??
            10;
        await runtime.triggerNotify(
          title: title,
          body: text,
          icon: icon,
          priority: priority,
          seconds: seconds,
        );
        _json(request, {'ok': true, 'title': title});
        return;
      }
      if (request.method == 'POST' && path == '/api/roomba/status') {
        final body = await utf8.decoder.bind(request).join();
        final map = body.isEmpty
            ? <String, dynamic>{}
            : jsonDecode(body) as Map<String, dynamic>;
        await runtime.updateRoombaStatus(map);
        _json(request, {'ok': true});
        return;
      }
      if (request.method == 'POST' && path == '/api/match-event/test') {
        final body = await utf8.decoder.bind(request).join();
        final map = body.isEmpty
            ? <String, dynamic>{}
            : jsonDecode(body) as Map<String, dynamic>;
        final kind = (map['kind'] as String? ?? 'yellow').trim().toLowerCase();
        const allowed = {
          'yellow',
          'red',
          'sub',
          'substitution',
          'kickoff',
          'debut',
          'start',
          'ht',
          'halftime',
          'mitemps',
          '2nd',
          'secondhalf',
          'reprise',
          'ft',
          'fulltime',
          'fin',
        };
        if (!allowed.contains(kind)) {
          throw StateError(
            'kind invalide (yellow | red | sub | kickoff | ht | reprise | fin)',
          );
        }
        final normalized = kind == 'substitution' ? 'sub' : kind;
        await runtime.triggerMatchEvent(normalized);
        _json(request, {'ok': true, 'kind': normalized});
        return;
      }
      if (request.method == 'POST' && path == '/api/nala/test') {
        final body = await utf8.decoder.bind(request).join();
        final map = body.isEmpty
            ? <String, dynamic>{}
            : jsonDecode(body) as Map<String, dynamic>;
        final slot = (map['slot'] as String? ?? 'morning').trim().toLowerCase();
        const allowed = {
          'morning',
          'matin',
          '8h',
          'evening',
          'soir',
          '18h',
        };
        if (!allowed.contains(slot)) {
          throw StateError('slot invalide (morning | evening)');
        }
        final normalized = switch (slot) {
          'matin' || '8h' => 'morning',
          'soir' || '18h' => 'evening',
          _ => slot,
        };
        await runtime.triggerNalaFeed(normalized);
        _json(request, {'ok': true, 'slot': normalized});
        return;
      }
      if (request.method == 'POST' && path == '/api/doorbell/test') {
        await runtime.triggerDoorbell();
        _json(request, {'ok': true, 'kind': 'doorbell'});
        return;
      }
      if (request.method == 'POST' && path == '/api/live-ticker/test') {
        final body = await utf8.decoder.bind(request).join();
        final map = body.isEmpty
            ? <String, dynamic>{}
            : jsonDecode(body) as Map<String, dynamic>;
        final team = (map['team'] as String? ?? 'ls').trim().toLowerCase();
        if (team != 'ls' && team != 'fribourg' && team != 'fri') {
          throw StateError('team invalide (ls | fribourg)');
        }
        final normalized = team == 'fri' ? 'fribourg' : team;
        await runtime.triggerLiveTicker(normalized);
        _json(request, {'ok': true, 'team': normalized});
        return;
      }
      if (request.method == 'POST' && path == '/api/swiss/test') {
        final body = await utf8.decoder.bind(request).join();
        final map = body.isEmpty
            ? <String, dynamic>{}
            : jsonDecode(body) as Map<String, dynamic>;
        final sport = (map['sport'] as String? ?? 'football').trim().toLowerCase();
        const allowed = {
          'football',
          'foot',
          'nati',
          'soccer',
          'hockey',
          'suisse',
          'clear',
          'stop',
          'off',
        };
        if (!allowed.contains(sport)) {
          throw StateError(
            'sport invalide (football | hockey | clear)',
          );
        }
        final normalized = switch (sport) {
          'foot' || 'nati' || 'soccer' => 'football',
          'suisse' => 'hockey',
          'stop' || 'off' => 'clear',
          _ => sport,
        };
        await runtime.triggerSwissLive(normalized);
        _json(request, {'ok': true, 'sport': normalized});
        return;
      }
      if (request.method == 'POST' && path == '/api/ski/test') {
        final body = await utf8.decoder.bind(request).join();
        final map = body.isEmpty
            ? <String, dynamic>{}
            : jsonDecode(body) as Map<String, dynamic>;
        final mode = (map['mode'] as String? ?? 'live').trim().toLowerCase();
        final normalized = (mode == 'clear' || mode == 'stop' || mode == 'off')
            ? 'clear'
            : 'live';
        await runtime.triggerSkiLive(normalized);
        _json(request, {'ok': true, 'mode': normalized});
        return;
      }
      if (request.method == 'POST' && path == '/api/screen/dnd') {
        final body = await utf8.decoder.bind(request).join();
        final map = body.isEmpty
            ? <String, dynamic>{}
            : jsonDecode(body) as Map<String, dynamic>;
        await runtime.setDnd(map['on'] == true);
        _json(request, {'ok': true, 'status': runtime.toStatusJson()});
        return;
      }
      if (request.method == 'POST' && path == '/api/system/poweroff') {
        // Répond avant extinction pour que le client reçoive l'ACK.
        _json(request, {'ok': true, 'message': 'Extinction…'});
        unawaited(Future<void>.delayed(
          const Duration(milliseconds: 300),
          () => runtime.powerOff(),
        ));
        return;
      }
      if (request.method == 'POST' && path == '/api/system/reboot') {
        _json(request, {'ok': true, 'message': 'Redémarrage…'});
        unawaited(Future<void>.delayed(
          const Duration(milliseconds: 300),
          () => runtime.reboot(),
        ));
        return;
      }
      if (request.method == 'POST' && path == '/api/system/restart-app') {
        _json(request, {'ok': true, 'message': 'Relance app…'});
        unawaited(Future<void>.delayed(
          const Duration(milliseconds: 300),
          () => runtime.restartApp(),
        ));
        return;
      }
      if (request.method == 'POST' && path == '/api/system/update') {
        final builder = BytesBuilder(copy: false);
        await for (final chunk in request) {
          builder.add(chunk);
        }
        final bytes = builder.takeBytes();
        try {
          final result = await OtaUpdateService.applyZipBytes(bytes);
          _json(request, result);
        } catch (e) {
          request.response.statusCode = HttpStatus.badRequest;
          _json(request, {'ok': false, 'error': '$e'});
        }
        return;
      }
      final deviceSwitch = RegExp(r'^/api/devices/([^/]+)/switch$')
          .firstMatch(path);
      if (request.method == 'POST' && deviceSwitch != null) {
        final id = Uri.decodeComponent(deviceSwitch.group(1)!);
        final body = await utf8.decoder.bind(request).join();
        final map = jsonDecode(body) as Map<String, dynamic>;
        await runtime.setDevice(id, map['on'] == true);
        _json(request, {'ok': true, 'status': runtime.toStatusJson()});
        return;
      }
      if (request.method == 'GET' && path == '/api/music') {
        _json(request, {
          'ok': true,
          'music': runtime.toStatusJson()['music'],
        });
        return;
      }
      if (request.method == 'POST' && path == '/api/music/play-toggle') {
        await runtime.musicPlayToggle();
        _json(request, {'ok': true, 'status': runtime.toStatusJson()});
        return;
      }
      if (request.method == 'POST' && path == '/api/music/next') {
        await runtime.musicNext();
        _json(request, {'ok': true, 'status': runtime.toStatusJson()});
        return;
      }
      if (request.method == 'POST' && path == '/api/music/previous') {
        await runtime.musicPrevious();
        _json(request, {'ok': true, 'status': runtime.toStatusJson()});
        return;
      }
      if (request.method == 'GET' && path == '/api/music/speakers') {
        final music = NestMusicService(controller.config);
        final list = await music.listSpeakers();
        _json(request, {
          'ok': true,
          'speakers': list
              .map(
                (s) => {
                  'name': s.name,
                  'spotifyId': s.spotifyId,
                  'host': s.host,
                  'model': s.model,
                  'source': s.source,
                  'active': s.active,
                },
              )
              .toList(),
        });
        return;
      }
      if (request.method == 'POST' && path == '/api/music/start') {
        final body = await utf8.decoder.bind(request).join();
        final map =
            jsonDecode(body.isEmpty ? '{}' : body) as Map<String, dynamic>;
        final deviceName = (map['deviceName'] as String?)?.trim();
        final deviceId = (map['deviceId'] as String?)?.trim();
        if ((deviceName != null && deviceName.isNotEmpty) ||
            (deviceId != null && deviceId.isNotEmpty)) {
          final music = NestMusicService(
            controller.config,
            onRememberNestId: (id, {String? name}) async {
              // Id Connect seulement — le nom Nest reste celui du portail (Salon).
              await controller.replace(
                controller.config.copyWith(spotifyNestDeviceId: id),
              );
            },
          );
          await music.startMusic(
            deviceName: deviceName,
            deviceId: deviceId,
          );
        } else {
          // Sans appareil : le mural demandera le Nest via l’UI.
          await runtime.musicStart();
        }
        _json(request, {'ok': true, 'status': runtime.toStatusJson()});
        return;
      }
      if (request.method == 'POST' && path == '/api/music/stop') {
        await runtime.musicStop();
        _json(request, {'ok': true, 'status': runtime.toStatusJson()});
        return;
      }
      if (request.method == 'POST' && path == '/api/music/volume') {
        final body = await utf8.decoder.bind(request).join();
        final map = jsonDecode(body.isEmpty ? '{}' : body) as Map<String, dynamic>;
        final ratio = (map['volume'] as num?)?.toDouble() ??
            ((map['volumePercent'] as num?)?.toDouble() ?? 50) / 100.0;
        await runtime.musicVolume(ratio);
        _json(request, {'ok': true, 'status': runtime.toStatusJson()});
        return;
      }
      if (request.method == 'GET' && path == '/api/brief') {
        final brief = await BriefStore.load();
        if (brief == null) {
          _json(request, {
            'ok': true,
            'brief': null,
            'hint':
                'POST /api/brief (script externe). Contexte = planning manuel '
                '(réglages Brief matin). Trajet = OSRM/OSM.',
          });
          return;
        }
        _json(request, {'ok': true, 'brief': brief.toJson()});
        return;
      }
      if (request.method == 'POST' && path == '/api/brief') {
        final body = await utf8.decoder.bind(request).join();
        final map = jsonDecode(body.isEmpty ? '{}' : body) as Map<String, dynamic>;
        final brief = MorningBrief.fromJson(map);
        await BriefStore.save(brief);
        _json(request, {'ok': true, 'brief': brief.toJson()});
        return;
      }
      if (request.method == 'GET' && path == '/api/wifi') {
        _json(request, await wifi.status());
        return;
      }
      if (request.method == 'GET' && path == '/api/wifi/scan') {
        _json(request, {'networks': await wifi.scan()});
        return;
      }
      if (request.method == 'POST' && path == '/api/wifi/connect') {
        final body = await utf8.decoder.bind(request).join();
        final map = jsonDecode(body) as Map<String, dynamic>;
        final status = await wifi.connect(
          ssid: (map['ssid'] as String? ?? '').trim(),
          password: map['password'] as String? ?? '',
          country: map['country'] as String? ?? 'FR',
        );
        _json(request, {'ok': true, 'status': status});
        return;
      }
      if (request.method == 'POST' && path == '/api/tuya/test') {
        final body = await utf8.decoder.bind(request).join();
        final map = body.isEmpty
            ? <String, dynamic>{}
            : jsonDecode(body) as Map<String, dynamic>;
        var deviceId = (map['deviceId'] as String?)?.trim() ?? '';
        if (deviceId.isEmpty) {
          for (final d in controller.config.devices) {
            if (d.isTuya && (d.tuyaDeviceId?.isNotEmpty ?? false)) {
              deviceId = d.tuyaDeviceId!;
              break;
            }
          }
        }
        final tuya = TuyaService(controller.config.tuya);
        final result = await tuya.diagnose(deviceId);
        _json(request, result);
        return;
      }
      if (request.method == 'POST' && path == '/api/tuya/switch') {
        final body = await utf8.decoder.bind(request).join();
        final map = jsonDecode(body) as Map<String, dynamic>;
        var deviceId = (map['deviceId'] as String?)?.trim() ?? '';
        final on = map['on'] == true;
        if (deviceId.isEmpty) {
          for (final d in controller.config.devices) {
            if (d.isTuya && (d.tuyaDeviceId?.isNotEmpty ?? false)) {
              deviceId = d.tuyaDeviceId!;
              break;
            }
          }
        }
        if (deviceId.isEmpty) {
          throw StateError('Aucun device Tuya configure');
        }
        final tuya = TuyaService(controller.config.tuya);
        // Préférer local si une clé est connue pour ce device.
        DeviceConfig? match;
        for (final d in controller.config.devices) {
          if (d.tuyaDeviceId == deviceId) {
            match = d;
            break;
          }
        }
        if (match != null && match.hasLocalTuya) {
          final local = TuyaLocalService();
          final resolvedIp = await local.setSwitch(match, on);
          if (resolvedIp != null &&
              resolvedIp.isNotEmpty &&
              resolvedIp != (match.tuyaLocalIp ?? '')) {
            final nextDevices = controller.config.devices.map((d) {
              if (d.id != match!.id) return d;
              return d.copyWith(tuyaLocalIp: resolvedIp);
            }).toList();
            await controller.replace(
              controller.config.copyWith(devices: nextDevices),
            );
          }
        } else if (match != null && match.isTuya) {
          throw StateError(
            'Clé locale manquante — cloud Tuya désactivé. Relance le scan QR.',
          );
        } else {
          await tuya.setSwitch(
            deviceId,
            on,
            preferredCode: match?.tuyaSwitchCode,
          );
        }
        _json(request, {
          'ok': true,
          'deviceId': deviceId,
          'on': on,
          'mode': (match != null && match.hasLocalTuya) ? 'local' : 'cloud',
          'message': on ? 'Lampe allumee' : 'Lampe eteinte',
        });
        return;
      }
      if (request.method == 'POST' && path == '/api/tuya/local-keys') {
        final cfg = controller.config;
        final local = TuyaLocalService();
        final result = await local.cloudKeys(
          accessId: cfg.tuya.accessId,
          accessSecret: cfg.tuya.accessSecret,
          region: 'eu',
        );
        if (result['ok'] != true) {
          _json(request, result);
          return;
        }
        final found = (result['devices'] as List? ?? const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        final byId = {
          for (final d in found)
            if ((d['id'] ?? '').toString().isNotEmpty)
              d['id'].toString(): d,
        };
        final nextDevices = cfg.devices.map((d) {
          final tid = d.tuyaDeviceId?.trim() ?? '';
          final info = byId[tid];
          if (info == null) return d;
          final key = (info['localKey'] ?? '').toString().trim();
          final ip = (info['ip'] ?? '').toString().trim();
          if (key.isEmpty) return d;
          return DeviceConfig(
            id: d.id,
            name: d.name,
            kind: d.kind,
            provider: d.provider,
            onUrl: d.onUrl,
            offUrl: d.offUrl,
            stateUrl: d.stateUrl,
            tuyaDeviceId: d.tuyaDeviceId,
            tuyaLocalKey: key,
            tuyaLocalIp: ip.isEmpty ? d.tuyaLocalIp : ip,
            tuyaSwitchCode: d.tuyaSwitchCode ?? 'switch_led',
          );
        }).toList();
        final updated = cfg.copyWith(devices: nextDevices);
        await controller.replace(updated);
        final withKey =
            nextDevices.where((d) => (d.tuyaLocalKey ?? '').isNotEmpty).length;
        final configuredIds = {
          for (final d in nextDevices)
            if ((d.tuyaDeviceId ?? '').trim().isNotEmpty)
              d.tuyaDeviceId!.trim(),
        };
        _json(request, {
          'ok': true,
          'saved': withKey,
          'devices': nextDevices.map((d) => d.toJson()).toList(),
          // Liste complète Smart Life pour l’explorateur du portail
          'smartLife': found.map((d) {
            final id = (d['id'] ?? '').toString();
            return {
              ...d,
              'onScreen': configuredIds.contains(id),
            };
          }).toList(),
          'hint': withKey > 0
              ? 'Clés locales enregistrées — contrôle LAN sans quota cloud.'
              : 'Aucune clé trouvée. Étends le Trial Tuya puis réessaie.',
        });
        return;
      }
      if (request.method == 'POST' && path == '/api/spotify/disconnect') {
        await controller.replace(
          controller.config.copyWith(
            spotifyRefreshToken: '',
            spotifyNestDeviceId: '',
            spotifyVisiblePlaylistIds: const [],
          ),
        );
        _json(request, {
          'ok': true,
          'message':
              'Compte Spotify déconnecté. Reconnecte avec spotify-connect.ps1',
        });
        return;
      }
      if (request.method == 'POST' &&
          path == '/api/spotify/clear-playlist-filter') {
        await controller.replace(
          controller.config.copyWith(
            spotifyVisiblePlaylistIds: const [],
          ),
        );
        _json(request, {
          'ok': true,
          'message': 'Filtre playlists réinitialisé (toutes visibles)',
        });
        return;
      }
      if (request.method == 'GET' && path == '/api/spotify/login') {
        final cfg = controller.config;
        if (cfg.spotifyClientId.trim().isEmpty) {
          throw StateError('Enregistre d abord le Client ID Spotify');
        }
        // Spotify n'autorise le redirect HTTP que vers 127.0.0.1 —
        // si on arrive via salon.local, le callback tombe sur le PC (refus).
        final reqHost = (request.headers.host ?? '').toLowerCase();
        final loopback = reqHost.startsWith('127.0.0.1') ||
            reqHost.startsWith('localhost');
        if (!loopback) {
          request.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.html
            ..write('''
<!doctype html><meta charset="utf-8">
<title>Spotify — tunnel requis</title>
<body style="font-family:system-ui;max-width:36rem;margin:3rem auto;line-height:1.5">
<h1>Connexion Spotify</h1>
<p>Spotify renvoie toujours vers <code>http://127.0.0.1:8080</code>.
Depuis <strong>salon.local</strong>, ton PC n’écoute pas ce port → erreur « connexion refusée ».</p>
<p><strong>Sur le PC</strong>, lance :</p>
<pre style="background:#111;color:#eee;padding:12px;border-radius:8px">powershell -ExecutionPolicy Bypass -File .\\scripts\\spotify-connect.ps1</pre>
<p>Puis connecte Spotify dans la page ouverte en 127.0.0.1.</p>
<p><a href="/">← Retour portail</a></p>
</body>''');
          await request.response.close();
          return;
        }
        // Force le re-consent pour récupérer les scopes playlists.
        final auth = Uri.https('accounts.spotify.com', '/authorize', {
          'client_id': cfg.spotifyClientId.trim(),
          'response_type': 'code',
          'redirect_uri': _spotifyRedirectUri,
          'scope':
              'user-read-playback-state user-modify-playback-state '
              'user-read-currently-playing playlist-read-private '
              'playlist-read-collaborative user-library-read '
              'user-read-recently-played',
          'show_dialog': 'true',
        });
        request.response
          ..statusCode = HttpStatus.movedTemporarily
          ..headers.set(HttpHeaders.locationHeader, auth.toString())
          ..close();
        return;
      }
      if (request.method == 'GET' && path == '/api/spotify/diagnose') {
        final music = NestMusicService(controller.config);
        final result = await music.diagnose();
        _json(request, result);
        return;
      }
      if (request.method == 'GET' && path == '/api/spotify/playlists') {
        final music = NestMusicService(controller.config);
        final list =
            await music.fetchPlaylists(applyVisibilityFilter: false);
        _json(request, {
          'ok': true,
          'showLiked': controller.config.spotifyShowLiked,
          'visibleIds': controller.config.spotifyVisiblePlaylistIds,
          'spotifyUser': music.lastSpotifyUserLabel,
          'apiTotal': music.lastSpotifyPlaylistTotal,
          'playlists': list
              .where((p) => !p.isLikedSongs)
              .map((p) => {
                    'id': p.id,
                    'name': p.name,
                    'uri': p.uri,
                    'imageUrl': p.imageUrl,
                    'trackCount': p.trackCount,
                    'canBrowse': p.canBrowse,
                  })
              .toList(),
        });
        return;
      }
      if (request.method == 'GET' &&
          path.startsWith('/api/spotify/playlist/') &&
          path.endsWith('/tracks')) {
        final id = path
            .substring('/api/spotify/playlist/'.length)
            .replaceAll(RegExp(r'/tracks$'), '');
        if (id.isEmpty) {
          _json(request, {'ok': false, 'error': 'id manquant'});
          return;
        }
        final music = NestMusicService(controller.config);
        final tracks = await music.fetchPlaylistTracks(id);
        _json(request, {
          'ok': true,
          'id': id,
          'tracks': tracks
              .map((t) => {
                    'id': t.id,
                    'name': t.name,
                    'uri': t.uri,
                    'artists': t.artists,
                    'durationMs': t.durationMs,
                  })
              .toList(),
        });
        return;
      }
      if (request.method == 'GET' && path == '/api/spotify/callback') {
        final code = request.uri.queryParameters['code'];
        final err = request.uri.queryParameters['error'];
        if (err != null) {
          request.response
            ..statusCode = HttpStatus.movedTemporarily
            ..headers.set(
              HttpHeaders.locationHeader,
              '$_spotifyBrowserOrigin/?spotify=err&msg=${Uri.encodeComponent(err)}',
            )
            ..close();
          return;
        }
        if (code == null || code.isEmpty) {
          throw StateError('Code Spotify manquant');
        }
        final cfg = controller.config;
        final basic = base64.encode(
          utf8.encode(
            '${cfg.spotifyClientId.trim()}:${cfg.spotifyClientSecret.trim()}',
          ),
        );
        final tokenRes = await HttpClient()
            .postUrl(Uri.parse('https://accounts.spotify.com/api/token'))
            .then((req) async {
          req.headers.set(HttpHeaders.authorizationHeader, 'Basic $basic');
          req.headers.contentType =
              ContentType('application', 'x-www-form-urlencoded');
          req.write(
            'grant_type=authorization_code&code=${Uri.encodeComponent(code)}'
            '&redirect_uri=${Uri.encodeComponent(_spotifyRedirectUri)}',
          );
          return req.close();
        });
        final tokenBody =
            await tokenRes.transform(utf8.decoder).join();
        final tokenMap = jsonDecode(tokenBody) as Map<String, dynamic>;
        if (tokenRes.statusCode >= 300) {
          throw StateError('Spotify token: $tokenBody');
        }
        final refresh = tokenMap['refresh_token'] as String? ?? '';
        final accessOk = tokenMap['access_token'] != null;
        if (!accessOk) throw StateError('Spotify: pas de access_token');
        await controller.replace(
          cfg.copyWith(
            spotifyRefreshToken: refresh.isNotEmpty
                ? refresh
                : cfg.spotifyRefreshToken,
            // Nouveau compte → ne pas garder le filtre playlists de l’ancien.
            spotifyVisiblePlaylistIds: const [],
          ),
        );
        request.response
          ..statusCode = HttpStatus.movedTemporarily
          ..headers.set(
            HttpHeaders.locationHeader,
            '$_spotifyBrowserOrigin/?spotify=ok',
          )
          ..close();
        return;
      }

      if (request.method == 'GET' && path == '/api/files') {
        await _handleFilesList(request);
        return;
      }
      if (request.method == 'GET' && path == '/api/files/preview') {
        await _handleFilesPreview(request);
        return;
      }
      if (request.method == 'GET' && path == '/api/files/download') {
        await _handleFilesDownload(request);
        return;
      }
      if (request.method == 'GET' && path == '/api/files/disk') {
        await _handleFilesDisk(request);
        return;
      }
      if (request.method == 'POST' && path == '/api/files/mkdir') {
        await _handleFilesMkdir(request);
        return;
      }
      if (request.method == 'POST' && path == '/api/files/upload') {
        await _handleFilesUpload(request);
        return;
      }
      if (request.method == 'POST' && path == '/api/files/rename') {
        await _handleFilesRename(request);
        return;
      }
      if (request.method == 'POST' && path == '/api/files/copy') {
        await _handleFilesCopy(request);
        return;
      }
      if (request.method == 'DELETE' && path == '/api/files') {
        await _handleFilesDelete(request);
        return;
      }

      if (request.method == 'GET' && path == '/api/wallpapers') {
        await _handleWallpapersList(request);
        return;
      }
      if (request.method == 'POST' && path == '/api/wallpapers/upload') {
        await _handleWallpapersUpload(request);
        return;
      }
      if (request.method == 'POST' && path == '/api/wallpapers/select') {
        await _handleWallpapersSelect(request);
        return;
      }
      if (request.method == 'DELETE' && path == '/api/wallpapers') {
        await _handleWallpapersDelete(request);
        return;
      }
      if (request.method == 'GET' && path == '/api/wallpapers/file') {
        await _handleWallpapersFile(request);
        return;
      }

      request.response
        ..statusCode = HttpStatus.notFound
        ..write('Not found')
        ..close();
    } catch (error, stack) {
      request.response
        ..statusCode = HttpStatus.internalServerError
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({'ok': false, 'error': '$error', 'stack': '$stack'}))
        ..close();
    }
  }

  String _fsHome() {
    final home = Platform.environment['HOME']?.trim();
    if (home != null && home.isNotEmpty) return home;
    return '/home/salon';
  }

  /// Nom de fichier/dossier fiable (évite le segment vide des URI de dossiers).
  String _fsBasename(String path) {
    final normalized = path.replaceAll('\\', '/');
    final parts =
        normalized.split('/').where((s) => s.isNotEmpty).toList(growable: false);
    if (parts.isEmpty) return path;
    return parts.last;
  }

  /// Résout un chemin demandé (absolu ou ~) vers un chemin absolu normalisé.
  String _resolveFsPath(String? raw) {
    final home = _fsHome();
    var input = (raw ?? '').trim();
    if (input.isEmpty) return home;
    if (input == '~') return home;
    if (input.startsWith('~/')) {
      input = '$home${input.substring(1)}';
    }
    final entity = File(input);
    return entity.absolute.path;
  }

  /// Jail : racines autorisées + refuse secrets (sessions, clés, ldap.env…).
  String? _jailFsPath(String? raw) {
    final absolute = _resolveFsPath(raw).replaceAll('\\', '/');
    String canonical;
    try {
      final type = FileSystemEntity.typeSync(absolute, followLinks: false);
      if (type == FileSystemEntityType.notFound) {
        canonical = absolute;
      } else {
        canonical =
            File(absolute).resolveSymbolicLinksSync().replaceAll('\\', '/');
      }
    } catch (_) {
      canonical = absolute;
    }
    while (canonical.contains('//')) {
      canonical = canonical.replaceAll('//', '/');
    }
    final lower = canonical.toLowerCase();
    for (final frag in _fsDeniedNameFragments) {
      if (lower.contains(frag.toLowerCase())) return null;
    }
    if (lower.startsWith('/etc/salon') ||
        lower.contains('/.ssh/') ||
        lower.endsWith('/.ssh')) {
      return null;
    }
    for (final root in _fsAllowedRoots) {
      if (canonical == root || canonical.startsWith('$root/')) {
        return canonical;
      }
    }
    return null;
  }

  String? _requireFsPath(HttpRequest request, String? raw) {
    final path = _jailFsPath(raw);
    if (path == null) {
      _json(request, {'ok': false, 'error': 'Chemin non autorisé'});
    }
    return path;
  }

  Future<void> _handleFilesList(HttpRequest request) async {
    final target = _requireFsPath(request, request.uri.queryParameters['path']);
    if (target == null) return;
    final type = FileSystemEntity.typeSync(target, followLinks: false);
    if (type == FileSystemEntityType.notFound) {
      _json(request, {'ok': false, 'error': 'Introuvable: $target'});
      return;
    }
    if (type != FileSystemEntityType.directory) {
      _json(request, {
        'ok': false,
        'error': 'Pas un dossier',
        'path': target,
        'isFile': true,
      });
      return;
    }

    final dir = Directory(target);
    final parent = dir.parent.path;
    final entries = <Map<String, dynamic>>[];
    try {
      await for (final entity in dir.list(followLinks: false)) {
        // pathSegments.last est souvent "" pour les dossiers (URI se terminant par /).
        final name = _fsBasename(entity.path);
        if (name.isEmpty || name == '.' || name == '..') continue;
        final st = await entity.stat();
        final isDir = st.type == FileSystemEntityType.directory;
        final isLink = st.type == FileSystemEntityType.link;
        entries.add({
          'name': name,
          'path': entity.path,
          'isDir': isDir,
          'isLink': isLink,
          'size': isDir ? 0 : st.size,
          'modified': st.modified.toIso8601String(),
        });
      }
    } on FileSystemException catch (e) {
      _json(request, {
        'ok': false,
        'error': e.message,
        'path': target,
        'osError': e.osError?.message,
      });
      return;
    }

    entries.sort((a, b) {
      final ad = a['isDir'] == true;
      final bd = b['isDir'] == true;
      if (ad != bd) return ad ? -1 : 1;
      return (a['name'] as String)
          .toLowerCase()
          .compareTo((b['name'] as String).toLowerCase());
    });

    final disk = await _diskUsage(target);
    _json(request, {
      'ok': true,
      'path': target,
      'parent': parent == target ? null : parent,
      'home': _fsHome(),
      'entries': entries,
      'disk': disk,
      'shortcuts': [
        {'label': 'Accueil', 'path': _fsHome()},
        {'label': 'Salon app', 'path': '/opt/salon'},
        {'label': 'Config', 'path': '/var/lib/salon'},
        {'label': 'Photos', 'path': '/var/lib/salon/photos'},
        {'label': 'Tmp', 'path': '/tmp'},
      ],
    });
  }

  Future<void> _handleFilesPreview(HttpRequest request) async {
    final target = _requireFsPath(request, request.uri.queryParameters['path']);
    if (target == null) return;
    final file = File(target);
    if (!await file.exists()) {
      _json(request, {'ok': false, 'error': 'Fichier introuvable'});
      return;
    }
    final st = await file.stat();
    if (st.type != FileSystemEntityType.file) {
      _json(request, {'ok': false, 'error': 'Ce n’est pas un fichier'});
      return;
    }
    const maxBytes = 200 * 1024;
    final length = st.size;
    final truncated = length > maxBytes;
    final bytes = await file.openRead(0, truncated ? maxBytes : null).fold<List<int>>(
      <int>[],
      (prev, chunk) => prev..addAll(chunk),
    );
    String? text;
    var binary = false;
    try {
      text = utf8.decode(bytes, allowMalformed: false);
      if (text.contains('\u0000')) {
        binary = true;
        text = null;
      }
    } catch (_) {
      binary = true;
      text = null;
    }
    _json(request, {
      'ok': true,
      'path': target,
      'name': _fsBasename(target),
      'size': length,
      'truncated': truncated,
      'binary': binary,
      'text': text,
      'downloadUrl':
          '/api/files/download?path=${Uri.encodeQueryComponent(target)}',
    });
  }

  Future<void> _handleFilesDownload(HttpRequest request) async {
    final target = _requireFsPath(request, request.uri.queryParameters['path']);
    if (target == null) return;
    final file = File(target);
    if (!await file.exists()) {
      request.response
        ..statusCode = HttpStatus.notFound
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({'ok': false, 'error': 'Introuvable'}))
        ..close();
      return;
    }
    final st = await file.stat();
    if (st.type != FileSystemEntityType.file) {
      request.response
        ..statusCode = HttpStatus.badRequest
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({'ok': false, 'error': 'Pas un fichier'}))
        ..close();
      return;
    }
    final name = _fsBasename(target);
    _cors(request);
    request.response
      ..statusCode = HttpStatus.ok
      ..headers.contentType = ContentType.binary
      ..headers.set(
        HttpHeaders.contentDisposition,
        'attachment; filename="${name.replaceAll('"', '_')}"',
      )
      ..headers.contentLength = st.size;
    await request.response.addStream(file.openRead());
    await request.response.close();
  }

  bool _fsMutableAllowed(String path) => _jailFsPath(path) != null;

  Future<Map<String, dynamic>> _diskUsage(String path) async {
    try {
      final r = await Process.run('df', ['-B1', path]);
      if (r.exitCode != 0) throw StateError('${r.stderr}');
      final parts = '${r.stdout}'
          .trim()
          .split('\n')
          .last
          .split(RegExp(r'\s+'));
      // Filesystem Size Used Avail Use% Mounted
      if (parts.length >= 5) {
        final total = int.tryParse(parts[1]) ?? 0;
        final used = int.tryParse(parts[2]) ?? 0;
        final free = int.tryParse(parts[3]) ?? 0;
        final pct = int.tryParse(parts[4].replaceAll('%', '')) ?? 0;
        return {
          'ok': true,
          'total': total,
          'used': used,
          'free': free,
          'percent': pct,
          'mount': parts.length > 5 ? parts.sublist(5).join(' ') : path,
        };
      }
    } catch (_) {}
    return {
      'ok': false,
      'total': 0,
      'used': 0,
      'free': 0,
      'percent': 0,
    };
  }

  Future<void> _handleFilesDisk(HttpRequest request) async {
    final target = _requireFsPath(request, request.uri.queryParameters['path']);
    if (target == null) return;
    final info = await _diskUsage(target);
    _json(request, info);
  }

  Future<Map<String, dynamic>> _readJsonBody(HttpRequest request) async {
    final body = await utf8.decoder.bind(request).join();
    if (body.trim().isEmpty) return {};
    final map = jsonDecode(body);
    if (map is Map<String, dynamic>) return map;
    if (map is Map) return Map<String, dynamic>.from(map);
    return {};
  }

  Future<void> _handleFilesMkdir(HttpRequest request) async {
    final map = await _readJsonBody(request);
    final parent = _requireFsPath(request, map['path']?.toString());
    if (parent == null) return;
    final name = (map['name']?.toString() ?? '').trim();
    if (name.isEmpty || name.contains('/') || name.contains('\\') || name == '..') {
      request.response.statusCode = HttpStatus.badRequest;
      _json(request, {'ok': false, 'error': 'Nom invalide'});
      return;
    }
    final dest = '$parent${Platform.pathSeparator}$name';
    if (!_fsMutableAllowed(dest)) {
      request.response.statusCode = HttpStatus.forbidden;
      _json(request, {'ok': false, 'error': 'Dossier protégé'});
      return;
    }
    await Directory(dest).create(recursive: false);
    _json(request, {'ok': true, 'path': dest});
  }

  Future<void> _handleFilesUpload(HttpRequest request) async {
    final dirPath = _requireFsPath(request, request.uri.queryParameters['path']);
    if (dirPath == null) return;
    if (!_fsMutableAllowed(dirPath)) {
      request.response.statusCode = HttpStatus.forbidden;
      _json(request, {'ok': false, 'error': 'Dossier protégé'});
      return;
    }
    if (!await Directory(dirPath).exists()) {
      request.response.statusCode = HttpStatus.badRequest;
      _json(request, {'ok': false, 'error': 'Dossier introuvable'});
      return;
    }
    var name = request.headers.value('x-filename') ??
        request.headers.value('X-Filename') ??
        'upload.bin';
    name = name.replaceAll(RegExp(r'[\\/]+'), '').trim();
    if (name.isEmpty || name == '..') name = 'upload.bin';
    final dest = File('$dirPath${Platform.pathSeparator}$name');
    final builder = BytesBuilder(copy: false);
    await for (final chunk in request) {
      builder.add(chunk);
      if (builder.length > 80 * 1024 * 1024) {
        request.response.statusCode = HttpStatus.badRequest;
        _json(request, {'ok': false, 'error': 'Max 80 Mo'});
        return;
      }
    }
    await dest.writeAsBytes(builder.takeBytes(), flush: true);
    _json(request, {'ok': true, 'path': dest.path, 'name': name});
  }

  Future<void> _handleFilesRename(HttpRequest request) async {
    final map = await _readJsonBody(request);
    final from = _requireFsPath(request, map['from']?.toString());
    if (from == null) return;
    final to = _requireFsPath(request, map['to']?.toString());
    if (to == null) return;
    final type = FileSystemEntity.typeSync(from, followLinks: false);
    if (type == FileSystemEntityType.notFound) {
      request.response.statusCode = HttpStatus.notFound;
      _json(request, {'ok': false, 'error': 'Source introuvable'});
      return;
    }
    if (FileSystemEntity.typeSync(to, followLinks: false) !=
        FileSystemEntityType.notFound) {
      request.response.statusCode = HttpStatus.conflict;
      _json(request, {'ok': false, 'error': 'La destination existe déjà'});
      return;
    }
    if (type == FileSystemEntityType.directory) {
      await Directory(from).rename(to);
    } else {
      await File(from).rename(to);
    }
    _json(request, {'ok': true, 'path': to});
  }

  Future<void> _handleFilesCopy(HttpRequest request) async {
    final map = await _readJsonBody(request);
    final from = _requireFsPath(request, map['from']?.toString());
    if (from == null) return;
    final to = _requireFsPath(request, map['to']?.toString());
    if (to == null) return;
    final type = FileSystemEntity.typeSync(from, followLinks: false);
    if (type == FileSystemEntityType.notFound) {
      request.response.statusCode = HttpStatus.notFound;
      _json(request, {'ok': false, 'error': 'Source introuvable'});
      return;
    }
    if (type == FileSystemEntityType.directory) {
      await _copyDirectory(Directory(from), Directory(to));
    } else {
      await File(from).copy(to);
    }
    _json(request, {'ok': true, 'path': to});
  }

  Future<void> _copyDirectory(Directory src, Directory dest) async {
    if (!await dest.exists()) await dest.create(recursive: true);
    await for (final entity in src.list(followLinks: false)) {
      final name = _fsBasename(entity.path);
      if (name.isEmpty) continue;
      final next = '${dest.path}${Platform.pathSeparator}$name';
      if (entity is Directory) {
        await _copyDirectory(entity, Directory(next));
      } else if (entity is File) {
        await entity.copy(next);
      }
    }
  }

  Future<void> _handleFilesDelete(HttpRequest request) async {
    final target = _requireFsPath(request, request.uri.queryParameters['path']);
    if (target == null) return;
    final type = FileSystemEntity.typeSync(target, followLinks: false);
    if (type == FileSystemEntityType.notFound) {
      request.response.statusCode = HttpStatus.notFound;
      _json(request, {'ok': false, 'error': 'Introuvable'});
      return;
    }
    if (type == FileSystemEntityType.directory) {
      await Directory(target).delete(recursive: true);
    } else {
      await File(target).delete();
    }
    _json(request, {'ok': true});
  }

  Map<String, dynamic> _wallpaperItem(File f) {
    final id = f.uri.pathSegments.isEmpty
        ? f.path.split(Platform.pathSeparator).last
        : f.uri.pathSegments.last;
    final stat = f.statSync();
    return {
      'id': id,
      'url': '/api/wallpapers/file?id=${Uri.encodeQueryComponent(id)}',
      'size': stat.size,
      'modifiedAt': stat.modified.toUtc().toIso8601String(),
    };
  }

  Future<void> _handleWallpapersList(HttpRequest request) async {
    try {
      final files = await WallpaperStore.listFiles();
      final selected = controller.config.wallpaperId.trim();
      _json(request, {
        'ok': true,
        'selected': selected,
        'items': [for (final f in files) _wallpaperItem(f)],
      });
    } catch (e) {
      request.response.statusCode = HttpStatus.internalServerError;
      _json(request, {'ok': false, 'error': 'Galerie: $e'});
    }
  }

  Future<void> _handleWallpapersUpload(HttpRequest request) async {
    await WallpaperStore.ensureDir();
    var name = request.headers.value('x-filename') ??
        request.headers.value('X-Filename') ??
        'fond.jpg';
    name = name.replaceAll(RegExp(r'[\\/]+'), '').trim();
    final id = WallpaperStore.newId(name);
    if (WallpaperStore.sanitizeId(id) == null) {
      request.response.statusCode = HttpStatus.badRequest;
      _json(request, {'ok': false, 'error': 'Format: jpg, png ou webp'});
      return;
    }
    final dest = WallpaperStore.fileForId(id)!;
    final builder = BytesBuilder(copy: false);
    await for (final chunk in request) {
      builder.add(chunk);
      if (builder.length > 25 * 1024 * 1024) {
        request.response.statusCode = HttpStatus.badRequest;
        _json(request, {'ok': false, 'error': 'Max 25 Mo'});
        return;
      }
    }
    final bytes = builder.takeBytes();
    if (bytes.isEmpty) {
      request.response.statusCode = HttpStatus.badRequest;
      _json(request, {'ok': false, 'error': 'Fichier vide'});
      return;
    }
    await dest.writeAsBytes(bytes, flush: true);
    await controller.replace(
      controller.config.copyWith(wallpaperId: id),
    );
    _json(request, {
      'ok': true,
      'item': _wallpaperItem(dest),
      'selected': id,
    });
  }

  Future<void> _handleWallpapersSelect(HttpRequest request) async {
    final map = await _readJsonBody(request);
    final raw = (map['id'] as String? ?? '').trim();
    if (raw.isEmpty) {
      await controller.replace(controller.config.copyWith(wallpaperId: ''));
      _json(request, {'ok': true, 'selected': ''});
      return;
    }
    final id = WallpaperStore.sanitizeId(raw);
    final file = id == null ? null : WallpaperStore.fileForId(id);
    if (id == null || file == null || !await file.exists()) {
      request.response.statusCode = HttpStatus.notFound;
      _json(request, {'ok': false, 'error': 'Image introuvable'});
      return;
    }
    await controller.replace(controller.config.copyWith(wallpaperId: id));
    _json(request, {'ok': true, 'selected': id});
  }

  Future<void> _handleWallpapersDelete(HttpRequest request) async {
    final id = WallpaperStore.sanitizeId(request.uri.queryParameters['id']);
    final file = id == null ? null : WallpaperStore.fileForId(id);
    if (id == null || file == null) {
      request.response.statusCode = HttpStatus.badRequest;
      _json(request, {'ok': false, 'error': 'Id invalide'});
      return;
    }
    if (await file.exists()) {
      await file.delete();
    }
    if (controller.config.wallpaperId.trim() == id) {
      await controller.replace(controller.config.copyWith(wallpaperId: ''));
    }
    _json(request, {
      'ok': true,
      'selected': controller.config.wallpaperId,
    });
  }

  Future<void> _handleWallpapersFile(HttpRequest request) async {
    final id = WallpaperStore.sanitizeId(request.uri.queryParameters['id']);
    final file = id == null ? null : WallpaperStore.fileForId(id);
    if (id == null || file == null || !await file.exists()) {
      request.response.statusCode = HttpStatus.notFound;
      _json(request, {'ok': false, 'error': 'Introuvable'});
      return;
    }
    final lower = id.toLowerCase();
    final ct = lower.endsWith('.png')
        ? ContentType('image', 'png')
        : lower.endsWith('.webp')
            ? ContentType('image', 'webp')
            : ContentType('image', 'jpeg');
    request.response.headers.contentType = ct;
    request.response.headers.set(
      HttpHeaders.cacheControlHeader,
      'private, max-age=3600',
    );
    await request.response.addStream(file.openRead());
    await request.response.close();
  }

  bool _isSecurityPath(String path) {
    return path == '/setup' ||
        path == '/api/security/status' ||
        path == '/api/security/password' ||
        path == '/api/security/totp/setup' ||
        path == '/api/security/totp/confirm' ||
        path == '/api/security/totp/reset';
  }

  Future<bool> _handleSecurityApi(HttpRequest request, String path) async {
    if (request.method == 'GET' && path == '/api/security/status') {
      final s = security.state;
      final session = _sessionOf(request);
      _json(request, {
        'ok': true,
        'connectedUser': _connectedPortalUser(request),
        'role': _connectedRole(request) ?? 'viewer',
        'source': session?.source ??
            (_isTrustedLocal(request) ? 'local' : null),
        'canWrite': _canWrite(request),
        'ldapEnabled': LdapAuthService.enabled,
        'accessGroup': 'salon',
        'adminUser': s.adminUser,
        'hasPassword': s.hasPassword,
        'hasTotp': s.hasTotp,
        'setupComplete': s.setupComplete,
        'weakDefault': !_isStrongPasswordHint(),
      });
      return true;
    }

    if (request.method == 'POST' && path == '/api/security/password') {
      final body = await utf8.decoder.bind(request).join();
      final map = jsonDecode(body.isEmpty ? '{}' : body) as Map<String, dynamic>;
      final current = (map['currentPassword'] as String? ?? '');
      final nextPass = (map['newPassword'] as String? ?? '');
      final nextUser = (map['username'] as String? ?? security.state.adminUser)
          .trim();
      if (security.state.hasPassword &&
          security.state.setupComplete &&
          !security.verifyPassword(security.state.adminUser, current)) {
        request.response.statusCode = HttpStatus.forbidden;
        _json(request, {'ok': false, 'error': 'Mot de passe actuel incorrect'});
        return true;
      }
      if (nextPass.length < 12) {
        request.response.statusCode = HttpStatus.badRequest;
        _json(request, {
          'ok': false,
          'error': 'Mot de passe trop court (min. 12 caractères)',
        });
        return true;
      }
      if (nextUser.isEmpty) {
        request.response.statusCode = HttpStatus.badRequest;
        _json(request, {'ok': false, 'error': 'Utilisateur requis'});
        return true;
      }
      await security.replace(
        security.state.copyWith(
          adminUser: nextUser,
          passwordHash: PasswordHasher.hash(nextPass),
          setupComplete: security.state.hasTotp,
        ),
      );
      _json(request, {'ok': true, 'setupComplete': security.state.setupComplete});
      return true;
    }

    if (request.method == 'POST' && path == '/api/security/totp/setup') {
      final secret = Totp.generateSecret();
      _totpSetupDraft = secret;
      final uri = Totp.otpauthUri(
        secret: secret,
        account: security.state.adminUser,
      );
      _json(request, {
        'ok': true,
        'secret': secret,
        'otpauth': uri,
        'qrDataUri': qrDataUri(uri, size: 220),
      });
      return true;
    }

    if (request.method == 'POST' && path == '/api/security/totp/confirm') {
      final body = await utf8.decoder.bind(request).join();
      final map = jsonDecode(body.isEmpty ? '{}' : body) as Map<String, dynamic>;
      final code = (map['code'] as String? ?? '');
      final draft = _totpSetupDraft;
      if (draft == null || draft.isEmpty) {
        request.response.statusCode = HttpStatus.badRequest;
        _json(request, {
          'ok': false,
          'error': 'Lance d’abord /api/security/totp/setup',
        });
        return true;
      }
      if (!Totp.verify(draft, code)) {
        request.response.statusCode = HttpStatus.badRequest;
        _json(request, {'ok': false, 'error': 'Code TOTP incorrect'});
        return true;
      }
      await security.replace(
        security.state.copyWith(
          totpSecret: draft,
          setupComplete: security.state.hasPassword,
        ),
      );
      _totpSetupDraft = null;
      if (security.state.setupComplete) {
        final token = _mintSession(
          user: security.state.adminUser,
          role: 'admin',
          source: 'local',
          displayName: security.state.adminUser,
        );
        _setSessionCookie(request, token);
      }
      _json(request, {'ok': true, 'setupComplete': security.state.setupComplete});
      return true;
    }

    if (request.method == 'POST' && path == '/api/security/totp/reset') {
      final body = await utf8.decoder.bind(request).join();
      final map = jsonDecode(body.isEmpty ? '{}' : body) as Map<String, dynamic>;
      final pass = map['password'] as String? ?? '';
      final code = map['code'] as String? ?? '';
      if (!security.verifyPassword(security.state.adminUser, pass)) {
        request.response.statusCode = HttpStatus.forbidden;
        _json(request, {'ok': false, 'error': 'Mot de passe incorrect'});
        return true;
      }
      if (security.state.hasTotp && !Totp.verify(security.state.totpSecret, code)) {
        request.response.statusCode = HttpStatus.forbidden;
        _json(request, {'ok': false, 'error': 'Code TOTP incorrect'});
        return true;
      }
      await security.replace(
        security.state.copyWith(clearTotp: true, setupComplete: false),
      );
      _totpSetupDraft = null;
      _json(request, {'ok': true});
      return true;
    }

    return false;
  }

  bool _isStrongPasswordHint() {
    // Heuristique : si le hash correspond encore à changeme → faible.
    return !PasswordHasher.verify('changeme', security.state.passwordHash);
  }

  void _json(HttpRequest request, Object data) {
    _cors(request);
    request.response
      ..statusCode = HttpStatus.ok
      ..headers.contentType = ContentType.json
      ..headers.set('Cache-Control', 'no-store')
      ..write(jsonEncode(data))
      ..close();
  }

  void _html(HttpRequest request, String html) {
    _cors(request);
    request.response
      ..statusCode = HttpStatus.ok
      ..headers.contentType = ContentType.html
      ..headers.set('Cache-Control', 'no-store')
      ..write(html)
      ..close();
  }
}

class _MfaPending {
  _MfaPending({required this.user, required this.expires});
  final String user;
  final DateTime expires;
}

String _authShellCss() => '''
  :root {
    --bg: #f5f6f8;
    --ink: #1a1f2c;
    --muted: #6b7280;
    --line: #e5e7eb;
    --card: #ffffff;
    --primary: #d71920;
    --primary-dark: #9a1016;
    --bad: #b42318;
    --shadow: 0 8px 24px rgba(26, 31, 44, 0.06);
    --radius: 14px;
    --font: "Segoe UI", system-ui, -apple-system, sans-serif;
    color-scheme: light dark;
  }
  @media (prefers-color-scheme: dark) {
    :root {
      --bg: #10151e;
      --ink: #e8eef7;
      --muted: #a8b3c5;
      --line: #2a3444;
      --card: #182031;
      --shadow: 0 8px 24px rgba(0, 0, 0, 0.35);
    }
  }
  * { box-sizing: border-box; }
  html, body { height: 100%; }
  body {
    margin: 0; min-height: 100%;
    font-family: var(--font); color: var(--ink);
    background: var(--bg); font-size: 15px; line-height: 1.45;
  }
  header.app-header {
    display: flex; justify-content: space-between; gap: 12px; align-items: center;
    padding: 14px 22px; color: #fff;
    background: linear-gradient(135deg, var(--primary), var(--primary-dark));
    box-shadow: 0 4px 16px rgba(215, 25, 32, 0.2);
  }
  .brand-title { font-size: 18px; font-weight: 700; }
  .header-subtitle { margin-top: 2px; font-size: 12px; opacity: .85; }
  .login-shell {
    min-height: calc(100vh - 78px); min-height: calc(100dvh - 78px);
    display: grid; place-items: center; padding: 28px 16px;
  }
  .card {
    background: var(--card); border: 1px solid var(--line);
    border-radius: var(--radius); box-shadow: var(--shadow);
    padding: 18px; margin-bottom: 14px;
  }
  .login-card { width: min(440px, 100%); padding: 28px; }
  .login-card h2 { margin: 0 0 8px; font-size: 30px; font-weight: 700; letter-spacing: -0.01em; }
  .muted { color: var(--muted); margin: 0 0 18px; }
  .chip {
    display: inline-flex; padding: 4px 9px; border-radius: 999px;
    background: #eef2f7; font-weight: 600; font-size: 12px; margin-bottom: 12px;
  }
  @media (prefers-color-scheme: dark) {
    .chip { background: #243044; }
  }
  label {
    display: block; margin: 12px 0 6px; font-weight: 700; font-size: 13px;
  }
  input {
    width: 100%; padding: 12px 13px; border-radius: 12px;
    border: 1px solid #d5dbe5; background: #fff; color: var(--ink);
    font: inherit; outline: none;
  }
  @media (prefers-color-scheme: dark) {
    input { background: #10151e; border-color: var(--line); color-scheme: dark; }
  }
  input:focus {
    border-color: #f0a0a3;
    box-shadow: 0 0 0 3px rgba(215, 25, 32, 0.15);
  }
  input[type="checkbox"] { width: auto; }
  button {
    display: inline-flex; align-items: center; justify-content: center;
    width: 100%; margin-top: 16px; padding: 11px 14px; min-height: 42px;
    border: 0; border-radius: 12px; background: var(--primary); color: #fff;
    font-weight: 700; font-size: 14px; cursor: pointer; font-family: inherit;
  }
  button:hover { filter: brightness(1.05); }
  .err {
    color: var(--bad); font-size: 13px; margin: 0 0 12px; padding: 12px 14px;
    border-radius: 14px; background: #fdecea; border: 1px solid #f5c2c0;
  }
  @media (prefers-color-scheme: dark) {
    .err { background: #3b1410; border-color: #7f1d1d; color: #fecaca; }
  }
  .hint { color: var(--muted); font-size: 13px; line-height: 1.45; margin: 0 0 14px; }
  .check {
    display: flex; align-items: center; gap: 10px;
    margin: 14px 0 4px; color: var(--ink); font-size: 13px;
    cursor: pointer; font-weight: 600;
  }
  .check input { accent-color: var(--primary); flex: 0 0 auto; }
  code {
    padding: 2px 6px; border-radius: 6px; background: #eef2f7;
    word-break: break-all; font-size: 12px;
  }
  @media (prefers-color-scheme: dark) {
    code { background: #0f172a; color: #fca5a5; }
  }
  #qrImg {
    display:block; margin: 12px auto 16px; width: 220px; height: 220px;
    background:#fff; padding:8px; border-radius:8px;
  }
  .flash {
    padding: 12px 14px; margin-bottom: 14px; border-radius: 14px;
    background: #eef2ff; border: 1px solid #c7d2fe;
  }
  @media (max-width: 720px) {
    .login-shell { padding: 18px 12px; }
    .login-card { padding: 20px 16px; }
    .login-card h2 { font-size: 22px; }
  }
''';

String _authPage({
  required String title,
  required String subtitle,
  required String body,
  String extraCss = '',
}) {
  return '''<!DOCTYPE html>
<html lang="fr">
<head>
<meta charset="utf-8"/>
<meta name="viewport" content="width=device-width, initial-scale=1"/>
<title>$title</title>
<style>${_authShellCss()}$extraCss</style>
</head>
<body>
<header class="app-header">
  <div>
    <div class="brand-title">Salon</div>
    <div class="header-subtitle">$subtitle</div>
  </div>
</header>
$body
</body>
</html>
''';
}

String _loginHtml({bool error = false}) {
  final errBlock = error
      ? '<div class="flash err" style="background:#fdecea;border-color:#f5c2c0;color:#b42318">Identifiants incorrects.</div>'
      : '';
  return _authPage(
    title: 'Salon — Connexion',
    subtitle: 'Accès sécurisé',
    body: '''
<div class="login-shell">
  <form class="card login-card" method="post" action="/login" autocomplete="username">
    <div class="chip">Active Directory</div>
    <h2>Connexion</h2>
    <p class="muted">Connexion Active Directory</p>
    $errBlock
    <label for="username">Identifiant</label>
    <input id="username" name="username" type="text" value="" autocomplete="username" placeholder="benjamin" required autofocus/>
    <label for="password">Mot de passe</label>
    <input id="password" name="password" type="password" autocomplete="current-password" required/>
    <button type="submit">Se connecter</button>
  </form>
</div>
''',
  );
}

String _mfaHtml({required String mfaToken, bool error = false}) {
  final errBlock = error
      ? '<div class="flash err" style="background:#fdecea;border-color:#f5c2c0;color:#b42318">Code incorrect ou expiré.</div>'
      : '';
  final safe = const HtmlEscape().convert(mfaToken);
  return _authPage(
    title: 'Salon — MFA',
    subtitle: 'Accès sécurisé',
    body: '''
<div class="login-shell">
  <form class="card login-card" method="post" action="/login/mfa" autocomplete="one-time-code">
    <div class="chip">MFA</div>
    <h2>Code à 6 chiffres</h2>
    <p class="muted">Entre le code de ton application d’authentification.</p>
    $errBlock
    <input type="hidden" name="t" value="$safe"/>
    <label for="code">Code MFA</label>
    <input id="code" name="code" type="text" inputmode="numeric" pattern="[0-9]{6}" maxlength="6" autocomplete="one-time-code" required autofocus/>
    <p class="muted">Session limitée à 1 heure d’inactivité.</p>
    <button type="submit">Valider</button>
  </form>
</div>
''',
  );
}

String _setupHtml() {
  return _authPage(
    title: 'Salon — Sécurité',
    subtitle: 'Premier verrouillage',
    extraCss: '''
  .step { display:none; }
  .step.on { display:block; }
  .ok { color:#157a3d; font-size:14px; margin:0 0 12px; font-weight:700; }
''',
    body: '''
<div class="login-shell">
  <div class="card login-card">
    <div class="chip">Setup</div>
    <h2>Sécurité</h2>
    <p class="muted">Mot de passe fort (≥12) puis MFA (Authenticator).</p>
    <p id="msg" class="err" style="display:none"></p>

    <div id="stepPass" class="step on">
      <p class="hint">Choisis un utilisateur et un mot de passe. Ensuite on ajoute le MFA.</p>
      <label for="username">Utilisateur</label>
      <input id="username" type="text" value="admin" autocomplete="username"/>
      <label for="password">Nouveau mot de passe</label>
      <input id="password" type="password" autocomplete="new-password"/>
      <label for="password2">Confirmation</label>
      <input id="password2" type="password" autocomplete="new-password"/>
      <button type="button" id="btnPass">Enregistrer le mot de passe</button>
    </div>

    <div id="stepTotp" class="step">
      <p class="hint">Scanne le QR avec Google Authenticator / Authy, puis entre le code à 6 chiffres.</p>
      <img id="qrImg" alt="QR MFA"/>
      <p class="hint">Secret : <code id="secret"></code></p>
      <label for="code">Code MFA</label>
      <input id="code" type="text" inputmode="numeric" maxlength="6" autocomplete="one-time-code"/>
      <button type="button" id="btnTotp">Activer le MFA</button>
    </div>

    <div id="stepDone" class="step">
      <p class="ok">Sécurité active. Tu peux ouvrir le portail.</p>
      <button type="button" onclick="location.href='/'">Ouvrir le portail</button>
    </div>
  </div>
</div>
<script>
async function j(url, body) {
  const r = await fetch(url, {
    method: 'POST',
    headers: {'Content-Type':'application/json'},
    credentials: 'same-origin',
    body: JSON.stringify(body || {})
  });
  const data = await r.json().catch(() => ({}));
  if (!r.ok || data.ok === false) throw new Error(data.error || ('HTTP '+r.status));
  return data;
}
function show(id) {
  document.querySelectorAll('.step').forEach(e => e.classList.remove('on'));
  document.getElementById(id).classList.add('on');
}
function err(m) {
  const el = document.getElementById('msg');
  el.style.display = m ? 'block' : 'none';
  el.textContent = m || '';
}
function showTotp(setup) {
  document.getElementById('secret').textContent = setup.secret;
  document.getElementById('qrImg').src = setup.qrDataUri || '';
  show('stepTotp');
}
document.getElementById('btnPass').onclick = async () => {
  err('');
  const p = document.getElementById('password').value;
  const p2 = document.getElementById('password2').value;
  if (p !== p2) return err('Les mots de passe ne correspondent pas');
  try {
    await j('/api/security/password', {
      username: document.getElementById('username').value.trim(),
      newPassword: p
    });
    showTotp(await j('/api/security/totp/setup', {}));
  } catch (e) { err(e.message); }
};
document.getElementById('btnTotp').onclick = async () => {
  err('');
  try {
    const data = await j('/api/security/totp/confirm', {
      code: document.getElementById('code').value.trim()
    });
    if (data.setupComplete) show('stepDone');
    else err('Mot de passe ou MFA manquant');
  } catch (e) { err(e.message); }
};
(async () => {
  try {
    const r = await fetch('/api/security/status', {credentials:'same-origin'});
    const s = await r.json();
    if (s.setupComplete) location.href = '/';
    else if (s.hasPassword && !s.hasTotp) {
      showTotp(await j('/api/security/totp/setup', {}));
    }
  } catch (_) {}
})();
</script>
''',
  );
}
