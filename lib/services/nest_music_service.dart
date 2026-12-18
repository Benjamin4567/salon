import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models.dart';

/// Titres / apps Cast fantômes (connexion vide, pas de musique).
const _phantomMediaTitles = {
  'default media receiver',
  'backdrop',
  'google cast',
  'chromecast',
  'nest hub',
  'nest mini',
  'google nest mini',
  'cast',
};

bool _isPhantomMediaTitle(String? raw) {
  final t = (raw ?? '').trim().toLowerCase();
  return t.isEmpty || _phantomMediaTitles.contains(t);
}

class NestPlayback {
  const NestPlayback({
    required this.playing,
    this.title,
    this.artist,
    this.album,
    this.trackId,
    this.deviceName,
    this.error,
    this.volume,
    this.albumArtUrl,
    this.progressMs,
    this.durationMs,
    this.onNest = false,
    this.controlVia = 'spotify',
  });

  final bool playing;
  final String? title;
  final String? artist;
  final String? album;
  final String? trackId;
  final String? deviceName;
  final String? error;

  /// Volume Spotify 0..1 (null si inconnu).
  final double? volume;

  /// URL cover album (Spotify CDN).
  final String? albumArtUrl;

  /// Progression piste (ms).
  final int? progressMs;
  final int? durationMs;

  /// True si l’appareil actif est une enceinte (Nest / Connect), pas le téléphone.
  final bool onNest;

  /// Canal de contrôle : spotify | ha | cast.
  final String controlVia;

  bool get hasTrack =>
      (title ?? '').trim().isNotEmpty && !_isPhantomMediaTitle(title);

  bool get usesExternalNestControl =>
      controlVia == 'ha' || controlVia == 'cast';

  String get displayTitle {
    final t = (title ?? '').trim();
    final a = (artist ?? '').trim();
    if (_isPhantomMediaTitle(t)) {
      return a.isEmpty ? 'Spotify' : a;
    }
    if (t.isEmpty && a.isEmpty) return 'Spotify';
    if (a.isEmpty) return t;
    if (t.isEmpty) return a;
    return '$t — $a';
  }

  double get progressRatio {
    final d = durationMs;
    final p = progressMs;
    if (d == null || d <= 0 || p == null) return 0;
    return (p / d).clamp(0.0, 1.0);
  }

  NestPlayback copyWith({
    bool? playing,
    String? title,
    String? artist,
    String? album,
    String? trackId,
    String? deviceName,
    String? error,
    double? volume,
    String? albumArtUrl,
    int? progressMs,
    int? durationMs,
    bool? onNest,
    String? controlVia,
    bool clearError = false,
    bool clearTrack = false,
  }) {
    return NestPlayback(
      playing: playing ?? this.playing,
      title: clearTrack ? null : (title ?? this.title),
      artist: clearTrack ? null : (artist ?? this.artist),
      album: clearTrack ? null : (album ?? this.album),
      trackId: clearTrack ? null : (trackId ?? this.trackId),
      deviceName: deviceName ?? this.deviceName,
      error: clearError ? null : (error ?? this.error),
      volume: clearTrack ? null : (volume ?? this.volume),
      albumArtUrl: clearTrack ? null : (albumArtUrl ?? this.albumArtUrl),
      progressMs: clearTrack ? null : (progressMs ?? this.progressMs),
      durationMs: clearTrack ? null : (durationMs ?? this.durationMs),
      onNest: onNest ?? this.onNest,
      controlVia: controlVia ?? this.controlVia,
    );
  }
}

class SpotifyPlaylist {
  const SpotifyPlaylist({
    required this.id,
    required this.name,
    required this.uri,
    this.imageUrl,
    this.trackCount = 0,
    this.isLikedSongs = false,
    this.canBrowse = true,
  });

  final String id;
  final String name;
  final String uri;
  final String? imageUrl;
  final int trackCount;
  final bool isLikedSongs;

  /// False = playlist suivie : Spotify refuse /items (403), lecture OK via context.
  final bool canBrowse;
}

class SpotifyTrack {
  const SpotifyTrack({
    required this.id,
    required this.name,
    required this.uri,
    this.artists = '',
    this.albumArtUrl,
    this.durationMs = 0,
  });

  final String id;
  final String name;
  final String uri;
  final String artists;
  final String? albumArtUrl;
  final int durationMs;

  String get displaySubtitle {
    if (artists.isEmpty) return '';
    return artists;
  }
}

/// Cible Nest / enceinte pour diffusion Spotify.
class NestSpeaker {
  const NestSpeaker({
    required this.name,
    this.spotifyId,
    this.host,
    this.model,
    this.source = 'cast',
    this.active = false,
  });

  final String name;
  final String? spotifyId;
  final String? host;
  final String? model;
  final String source; // cast | spotify
  final bool active;

  String get subtitle {
    final bits = <String>[];
    if ((model ?? '').trim().isNotEmpty) bits.add(model!.trim());
    if ((host ?? '').trim().isNotEmpty) bits.add(host!.trim());
    if (active) bits.add('actif');
    if (bits.isEmpty) {
      return source == 'spotify' ? 'Spotify Connect' : 'Google Cast';
    }
    return bits.join(' · ');
  }
}

/// Le Nest Cast a été réveillé mais Spotify Connect ne le voit pas encore.
class NestNeedsActivation implements Exception {
  NestNeedsActivation(this.deviceName, {this.detail});

  final String deviceName;
  final String? detail;

  @override
  String toString() {
    final d = (detail ?? '').trim();
    if (d.isEmpty) {
      return 'Nest « $deviceName » pas encore visible dans Spotify';
    }
    return 'Nest « $deviceName » : $d';
  }
}

/// Contrôle Spotify (Premium) → enceintes Nest / Connect actives.
class NestMusicService {
  NestMusicService(this.config, {this.onRememberNestId});

  AppConfig config;
  String? _accessToken;
  DateTime? _tokenExpiry;
  String? _deviceId;
  /// Anti-429 : ne pas spammer Spotify pendant le cooldown.
  DateTime? _rateLimitedUntil;
  int _rateLimitBackoffSec = 8;
  NestPlayback? _lastOkPlayback;

  /// Cache statut HA — évite un `Process.run` Python à chaque poll (~5 s).
  NestPlayback? _haStatusCache;
  DateTime? _haStatusCheckedAt;
  static const _haActiveTtl = Duration(seconds: 3);
  static const _haIdleProbe = Duration(seconds: 45);

  /// Persiste l'id Spotify Connect (+ nom) du Nest quand on le voit / choisit.
  final Future<void> Function(String deviceId, {String? name})? onRememberNestId;

  static const _pcTypes = {
    'Computer',
    'Smartphone',
    'Tablet',
  };

  bool _isSpeakerType(String type) => !_pcTypes.contains(type);

  void updateConfig(AppConfig next) {
    config = next;
    _accessToken = null;
    _tokenExpiry = null;
    _deviceId = null;
    _haStatusCache = null;
    _haStatusCheckedAt = null;
  }

  String get deviceName => config.nestDeviceName.trim().isEmpty
      ? 'Salon'
      : config.nestDeviceName.trim();

  bool _nameLooksLikeConfiguredNest(String raw) {
    final a = raw.trim().toLowerCase();
    final b = deviceName.toLowerCase();
    if (a.isEmpty || b.isEmpty) return false;
    if (a == b) return true;
    if (a.contains(b) || b.contains(a)) return true;
    // « Salon » seul matche « Nest Salon », « Google Nest Salon », etc.
    if (b == 'salon' && a.contains('salon') && !a.contains('chambre')) {
      return true;
    }
    return false;
  }

  bool get isConfigured =>
      config.spotifyClientId.trim().isNotEmpty &&
      config.spotifyClientSecret.trim().isNotEmpty &&
      config.spotifyRefreshToken.trim().isNotEmpty;

  /// Convertit https://open.spotify.com/playlist/ID → spotify:playlist:ID
  static String? normalizeSpotifyUri(String? raw) {
    final s = (raw ?? '').trim();
    if (s.isEmpty) return null;
    if (s.startsWith('spotify:')) return s;
    final uri = Uri.tryParse(s);
    if (uri == null) return s;
    final host = uri.host.toLowerCase();
    if (!host.contains('spotify.com')) return s;
    final parts = uri.pathSegments.where((p) => p.isNotEmpty).toList();
    if (parts.length >= 2) {
      final type = parts[0];
      final id = parts[1].split('?').first;
      if (id.isNotEmpty) return 'spotify:$type:$id';
    }
    return s;
  }

  Future<void> startMusic({
    String? deviceName,
    String? deviceId,
  }) async {
    await _ensureToken();
    final nest = await _findNestDeviceWithWake(
      preferredName: deviceName,
      preferredId: deviceId,
    );
    final playlist = normalizeSpotifyUri(config.spotifyPlaylistUri);
    await _playOnDevice(
      nest.id,
      contextUri: playlist,
    );
  }

  Future<void> play({
    String? deviceName,
    String? deviceId,
  }) async {
    if (await _shouldUseExternalNestControl()) {
      final ok = await _controlExternalNest('play');
      if (ok) return;
    }
    try {
      await _ensureToken();
      final nest = await _findNestDeviceWithWake(
        preferredName: deviceName,
        preferredId: deviceId,
      );
      // Reprend la file en cours — ne pas re-transfer qui coupe la queue.
      final res = await http
          .put(
            Uri.parse('https://api.spotify.com/v1/me/player/play').replace(
              queryParameters: {'device_id': nest.id},
            ),
            headers: _authHeaders(),
          )
          .timeout(const Duration(seconds: 12));
      if (res.statusCode >= 300 && res.statusCode != 204) {
        await _transferTo(nest.id, play: true);
      }
    } catch (_) {
      final ok = await _controlExternalNest('play');
      if (!ok) rethrow;
    }
  }

  /// Lance une playlist (et optionnellement une piste dedans) sur le Nest.
  Future<void> playPlaylist(
    String playlistUri, {
    String? trackUri,
    String? deviceName,
    String? deviceId,
  }) async {
    await _ensureToken();
    final nest = await _findNestDeviceWithWake(
      preferredName: deviceName,
      preferredId: deviceId,
    );
    await _playOnDevice(
      nest.id,
      contextUri: normalizeSpotifyUri(playlistUri),
      trackUri: normalizeSpotifyUri(trackUri),
    );
  }

  /// Lance une piste seule (hors contexte playlist).
  Future<void> playTrackUri(
    String trackUri, {
    String? deviceName,
    String? deviceId,
  }) async {
    await _ensureToken();
    final nest = await _findNestDeviceWithWake(
      preferredName: deviceName,
      preferredId: deviceId,
    );
    final uri = normalizeSpotifyUri(trackUri);
    if (uri == null) throw StateError('URI piste invalide');
    await _playOnDevice(nest.id, uris: [uri]);
  }

  /// Titres likés (bibliothèque).
  /// Si [trackUri] est fourni, démarre à ce titre puis enchaîne la suite.
  Future<void> playLikedSongs({
    String? trackUri,
    String? deviceName,
    String? deviceId,
  }) async {
    await _ensureToken();
    final nest = await _findNestDeviceWithWake(
      preferredName: deviceName,
      preferredId: deviceId,
    );
    // context_uri = file continu (pas une liste uris qui s’arrête).
    await _playOnDevice(
      nest.id,
      contextUri: 'spotify:collection:tracks',
      trackUri: normalizeSpotifyUri(trackUri),
    );
  }

  /// Liste les Nest / enceintes (Cast + Spotify Connect).
  Future<List<NestSpeaker>> listSpeakers() async {
    final byName = <String, NestSpeaker>{};

    // 1) Chromecast / Nest sur le LAN (même éteints / idle).
    try {
      final cast = await _listCastDevices();
      for (final d in cast) {
        final name = (d['name'] as String? ?? '').trim();
        if (name.isEmpty) continue;
        byName[_norm(name)] = NestSpeaker(
          name: name,
          host: (d['host'] as String?)?.trim(),
          model: (d['model'] as String?)?.trim(),
          source: 'cast',
        );
      }
    } catch (_) {}

    // 2) Appareils Spotify Connect déjà visibles.
    try {
      await _ensureToken();
      final spotify = await _listSpotifyDevices();
      for (final d in spotify) {
        if (_pcTypes.contains(d.type)) continue;
        final key = _norm(d.name);
        final prev = byName[key];
        byName[key] = NestSpeaker(
          name: d.name,
          spotifyId: d.id,
          host: prev?.host,
          model: (prev?.model?.isNotEmpty == true) ? prev!.model : d.type,
          source: prev == null ? 'spotify' : 'cast+spotify',
          active: d.active,
        );
      }
    } catch (_) {}

    final out = byName.values.toList()
      ..sort((a, b) {
        if (a.active != b.active) return a.active ? -1 : 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    return out;
  }

  Future<void> _playOnDevice(
    String deviceId, {
    String? contextUri,
    String? trackUri,
    List<String>? uris,
  }) async {
    // Évite transfer play:false si déjà sur le Nest — ça coupe la lecture.
    final activeId = await _currentActiveDeviceId();
    if (activeId != deviceId) {
      await _transferTo(deviceId, play: false);
      await Future<void>.delayed(const Duration(milliseconds: 350));
    }

    final body = <String, dynamic>{};
    if (uris != null && uris.isNotEmpty) {
      body['uris'] = uris;
    } else if (contextUri != null && contextUri.isNotEmpty) {
      body['context_uri'] = contextUri;
      if (trackUri != null && trackUri.isNotEmpty) {
        body['offset'] = {'uri': trackUri};
      }
    }

    final uri = Uri.parse(
      'https://api.spotify.com/v1/me/player/play',
    ).replace(queryParameters: {'device_id': deviceId});

    Future<http.Response> doPlay() => http
        .put(
          uri,
          headers: {
            ..._authHeaders(),
            if (body.isNotEmpty) 'Content-Type': 'application/json',
          },
          body: body.isEmpty ? null : jsonEncode(body),
        )
        .timeout(const Duration(seconds: 12));

    var res = await doPlay();
    if (res.statusCode >= 300 && res.statusCode != 204) {
      await _transferTo(deviceId, play: true);
      await Future<void>.delayed(const Duration(milliseconds: 350));
      res = await doPlay();
    }
    if (res.statusCode >= 300 && res.statusCode != 204) {
      throw StateError(_spotifyErr(res));
    }

    // Si le Nest a « bipé » puis coupé, relance sans écraser le contexte.
    await Future<void>.delayed(const Duration(milliseconds: 500));
    try {
      final st = await status();
      if (!st.playing) {
        final resume = await http
            .put(
              uri,
              headers: _authHeaders(),
            )
            .timeout(const Duration(seconds: 12));
        if (resume.statusCode >= 300 && resume.statusCode != 204) {
          await _transferTo(deviceId, play: true);
        }
      }
    } catch (_) {}
  }

  Future<String?> _currentActiveDeviceId() async {
    try {
      final res = await http
          .get(
            Uri.parse('https://api.spotify.com/v1/me/player'),
            headers: _authHeaders(),
          )
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 204 || res.body.trim().isEmpty) return null;
      if (res.statusCode >= 300) return null;
      final map = jsonDecode(res.body) as Map<String, dynamic>;
      final device = map['device'];
      if (device is Map) {
        final id = '${device['id'] ?? ''}'.trim();
        return id.isEmpty ? null : id;
      }
    } catch (_) {}
    return null;
  }

  /// Playlists de l’utilisateur (+ « Titres likés » en tête).
  /// Dernier libellé compte Spotify (pour l’UI musique).
  String? lastSpotifyUserLabel;

  /// Total annoncé par Spotify (peut > liste si playlists privées inaccessibles).
  int lastSpotifyPlaylistTotal = 0;

  Future<List<SpotifyPlaylist>> fetchPlaylists({
    int limit = 50,
    bool applyVisibilityFilter = true,
  }) async {
    await _ensureToken();
    final out = <SpotifyPlaylist>[];
    final seen = <String>{};
    final includeLiked =
        !applyVisibilityFilter || config.spotifyShowLiked;
    if (includeLiked) {
      out.add(
        const SpotifyPlaylist(
          id: '__liked__',
          name: 'Titres likés',
          uri: 'spotify:collection:tracks',
          trackCount: 0,
          isLikedSongs: true,
          canBrowse: true,
        ),
      );
      seen.add('__liked__');
    }
    String? myId;
    try {
      final me = await http
          .get(
            Uri.parse('https://api.spotify.com/v1/me'),
            headers: _authHeaders(),
          )
          .timeout(const Duration(seconds: 10));
      if (me.statusCode < 300) {
        final meMap = jsonDecode(me.body) as Map<String, dynamic>;
        myId = '${meMap['id'] ?? ''}'.trim();
        if (myId.isEmpty) myId = null;
        final display = '${meMap['display_name'] ?? ''}'.trim();
        lastSpotifyUserLabel =
            display.isNotEmpty ? display : (myId ?? lastSpotifyUserLabel);
      }
    } catch (_) {}

    // Spotify plafonne à 50 / page — on pagine jusqu’à tout récupérer.
    final pageSize = limit.clamp(1, 50);
    Uri? pageUri = Uri.parse('https://api.spotify.com/v1/me/playlists').replace(
      queryParameters: {
        'limit': '$pageSize',
        'offset': '0',
      },
    );
    var pages = 0;
    var apiTotal = 0;
    var nullSkipped = 0;
    while (pageUri != null && pages < 20) {
      pages += 1;
      final res = await http
          .get(pageUri, headers: _authHeaders())
          .timeout(const Duration(seconds: 15));
      if (res.statusCode == 403) {
        throw StateError(
          'Droit playlists manquant — reconnecte Spotify sur :8080 '
          '(login Spotify, accepter les nouveaux accès)',
        );
      }
      if (res.statusCode >= 300) {
        throw StateError(_spotifyErr(res));
      }
      final map = jsonDecode(res.body) as Map<String, dynamic>;
      apiTotal = (map['total'] as num?)?.toInt() ?? apiTotal;
      final items = map['items'] as List<dynamic>? ?? const [];
      for (final raw in items) {
        // Spotify met null pour playlists privées / inaccessibles.
        if (raw == null) {
          nullSkipped += 1;
          continue;
        }
        if (raw is! Map) continue;
        final pl = _playlistFromApiMap(
          Map<String, dynamic>.from(raw),
          myId: myId,
        );
        if (pl == null || seen.contains(pl.id)) continue;
        seen.add(pl.id);
        out.add(pl);
      }
      final next = '${map['next'] ?? ''}'.trim();
      pageUri = next.isEmpty ? null : Uri.tryParse(next);
    }
    lastSpotifyPlaylistTotal = apiTotal;

    // Complète avec les playlists vues récemment (scopes + Made for You).
    await _mergeRecentlyPlayedPlaylists(out, seen, myId: myId);

    if (nullSkipped > 0 && out.where((p) => !p.isLikedSongs).length < apiTotal) {
      // L’UI pourra afficher lastSpotifyPlaylistTotal vs liste réelle.
    }

    if (!applyVisibilityFilter) return out;
    final visible = config.spotifyVisiblePlaylistIds
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet();
    // Vide = toutes ; sinon filtre (liked déjà géré par spotifyShowLiked).
    if (visible.isEmpty) return out;
    return out
        .where((p) => p.isLikedSongs || visible.contains(p.id))
        .toList();
  }

  SpotifyPlaylist? _playlistFromApiMap(
    Map<String, dynamic> m, {
    String? myId,
  }) {
    final id = '${m['id'] ?? ''}'.trim();
    final uri = '${m['uri'] ?? ''}'.trim();
    if (id.isEmpty || uri.isEmpty) return null;
    final images = m['images'] as List<dynamic>? ?? const [];
    String? art;
    if (images.isNotEmpty && images.first is Map) {
      art = '${(images.first as Map)['url'] ?? ''}';
      if (art.isEmpty) art = null;
    }
    int trackCount = 0;
    final nestedItems = m['items'];
    if (nestedItems is Map) {
      trackCount = (nestedItems['total'] as num?)?.toInt() ?? 0;
    } else if (m['tracks'] is Map) {
      trackCount = ((m['tracks'] as Map)['total'] as num?)?.toInt() ?? 0;
    }
    final ownerId = '${(m['owner'] is Map) ? (m['owner'] as Map)['id'] : ''}';
    final owned = myId != null && ownerId.isNotEmpty && ownerId == myId;
    return SpotifyPlaylist(
      id: id,
      name: '${m['name'] ?? 'Playlist'}',
      uri: uri,
      imageUrl: art,
      trackCount: trackCount,
      canBrowse: owned,
    );
  }

  Future<void> _mergeRecentlyPlayedPlaylists(
    List<SpotifyPlaylist> out,
    Set<String> seen, {
    String? myId,
  }) async {
    try {
      final res = await http
          .get(
            Uri.parse('https://api.spotify.com/v1/me/player/recently-played')
                .replace(queryParameters: {'limit': '50'}),
            headers: _authHeaders(),
          )
          .timeout(const Duration(seconds: 12));
      if (res.statusCode >= 300) return;
      final map = jsonDecode(res.body) as Map<String, dynamic>;
      final items = map['items'] as List<dynamic>? ?? const [];
      final ids = <String>[];
      for (final raw in items) {
        if (raw is! Map) continue;
        final ctx = raw['context'];
        if (ctx is! Map) continue;
        if ('${ctx['type'] ?? ''}' != 'playlist') continue;
        final uri = '${ctx['uri'] ?? ''}'.trim();
        final id = uri.split(':').isNotEmpty ? uri.split(':').last : '';
        if (id.isEmpty || seen.contains(id) || ids.contains(id)) continue;
        ids.add(id);
      }
      // Contexte lecture en cours (souvent Top Titres / Daily Mix).
      try {
        final nowPlaying = await http
            .get(
              Uri.parse('https://api.spotify.com/v1/me/player'),
              headers: _authHeaders(),
            )
            .timeout(const Duration(seconds: 8));
        if (nowPlaying.statusCode < 300 && nowPlaying.body.trim().isNotEmpty) {
          final np = jsonDecode(nowPlaying.body);
          if (np is Map) {
            final ctx = np['context'];
            if (ctx is Map && '${ctx['type'] ?? ''}' == 'playlist') {
              final uri = '${ctx['uri'] ?? ''}'.trim();
              final id = uri.split(':').isNotEmpty ? uri.split(':').last : '';
              if (id.isNotEmpty && !seen.contains(id) && !ids.contains(id)) {
                ids.insert(0, id);
              }
            }
          }
        }
      } catch (_) {}

      for (final id in ids.take(25)) {
        if (seen.contains(id)) continue;
        try {
          final detail = await http
              .get(
                Uri.parse('https://api.spotify.com/v1/playlists/$id'),
                headers: _authHeaders(),
              )
              .timeout(const Duration(seconds: 10));
          if (detail.statusCode < 300) {
            final m = jsonDecode(detail.body) as Map<String, dynamic>;
            final pl = _playlistFromApiMap(m, myId: myId);
            if (pl == null || seen.contains(pl.id)) continue;
            seen.add(pl.id);
            out.add(pl);
            continue;
          }
          // Algo Spotify (Top Titres, Daily Mix…) : détail souvent 404,
          // mais la lecture via context_uri marche encore.
          final title = await _playlistTitleFallback(id);
          seen.add(id);
          out.add(
            SpotifyPlaylist(
              id: id,
              name: title ?? 'Playlist récente',
              uri: 'spotify:playlist:$id',
              canBrowse: false,
            ),
          );
        } catch (_) {}
      }
    } catch (_) {}
  }

  /// Nom via oEmbed public quand l’API playlist refuse les playlists algo.
  Future<String?> _playlistTitleFallback(String id) async {
    try {
      final res = await http
          .get(
            Uri.parse(
              'https://open.spotify.com/oembed',
            ).replace(queryParameters: {
              'url': 'https://open.spotify.com/playlist/$id',
            }),
          )
          .timeout(const Duration(seconds: 8));
      if (res.statusCode >= 300) return null;
      final m = jsonDecode(res.body);
      if (m is! Map) return null;
      final title = '${m['title'] ?? ''}'.trim();
      return title.isEmpty ? null : title;
    } catch (_) {
      return null;
    }
  }

  Future<List<SpotifyTrack>> fetchPlaylistTracks(
    String playlistId, {
    int limit = 100,
  }) async {
    if (playlistId == '__liked__') {
      return fetchLikedTracks(limit: limit);
    }
    await _ensureToken();
    final lim = '${limit.clamp(1, 100)}';
    final query = {
      'limit': lim,
      'market': 'from_token',
      'additional_types': 'track',
    };

    Future<http.Response> getPath(String path) => http
        .get(
          Uri.parse(
            'https://api.spotify.com/v1/playlists/$playlistId/$path',
          ).replace(queryParameters: query),
          headers: _authHeaders(),
        )
        .timeout(const Duration(seconds: 15));

    http.Response? res;
    // /items (API actuelle) puis /tracks (fallback) ; retry sur 503/429.
    for (final path in ['items', 'tracks']) {
      for (var attempt = 0; attempt < 3; attempt++) {
        try {
          final r = await getPath(path);
          res = r;
          if (r.statusCode == 200) break;
          if (r.statusCode == 403) {
            throw StateError(
              'Playlist non lisible (pas proprio / collaborateur) '
              'ou droit manquant — reconnecte Spotify sur :8080',
            );
          }
          if (r.statusCode == 503 ||
              r.statusCode == 502 ||
              r.statusCode == 429) {
            await Future<void>.delayed(
              Duration(milliseconds: 450 * (attempt + 1)),
            );
            continue;
          }
          break;
        } catch (e) {
          if (e is StateError) rethrow;
          await Future<void>.delayed(
            Duration(milliseconds: 450 * (attempt + 1)),
          );
        }
      }
      if (res?.statusCode == 200) break;
    }

    if (res == null) {
      throw StateError('Impossible de charger la playlist (réseau)');
    }
    if (res.statusCode >= 300) {
      throw StateError(_spotifyErr(res));
    }
    final map = jsonDecode(res.body) as Map<String, dynamic>;
    final items = map['items'] as List<dynamic>? ?? const [];
    final tracks = _parseTrackItems(items);
    if (tracks.isEmpty && items.isNotEmpty) {
      throw StateError(
        'Playlist lue mais titres indisponibles (région / épisodes).',
      );
    }
    return tracks;
  }

  Future<List<SpotifyTrack>> fetchLikedTracks({int limit = 50}) async {
    await _ensureToken();
    final res = await http
        .get(
          Uri.parse('https://api.spotify.com/v1/me/tracks').replace(
            queryParameters: {'limit': '${limit.clamp(1, 50)}'},
          ),
          headers: _authHeaders(),
        )
        .timeout(const Duration(seconds: 15));
    if (res.statusCode == 403) {
      throw StateError(
        'Droit bibliothèque manquant — reconnecte Spotify sur :8080',
      );
    }
    if (res.statusCode >= 300) {
      throw StateError(_spotifyErr(res));
    }
    final map = jsonDecode(res.body) as Map<String, dynamic>;
    return _parseTrackItems(map['items'] as List<dynamic>? ?? const []);
  }

  List<SpotifyTrack> _parseTrackItems(List<dynamic> items) {
    final out = <SpotifyTrack>[];
    for (final raw in items) {
      if (raw is! Map) continue;
      // API récente : champ `item` ; ancien : `track` (parfois bool false).
      Object? trackRaw = raw['item'];
      if (trackRaw is! Map) trackRaw = raw['track'];
      if (trackRaw is! Map) continue;
      final track = Map<String, dynamic>.from(trackRaw);
      // Ignore podcasts / fichiers locaux.
      if ('${track['type'] ?? 'track'}' == 'episode') continue;
      final id = '${track['id'] ?? ''}';
      final uri = '${track['uri'] ?? ''}';
      if (id.isEmpty || uri.isEmpty) continue;
      if (!uri.startsWith('spotify:track:')) continue;
      final artists = (track['artists'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((a) => '${a['name'] ?? ''}')
          .where((s) => s.isNotEmpty)
          .join(', ');
      final albumRaw = track['album'];
      final album = albumRaw is Map
          ? Map<String, dynamic>.from(albumRaw)
          : null;
      final images = album?['images'] as List<dynamic>? ?? const [];
      String? art;
      if (images.isNotEmpty) {
        final pick = images.length > 1 ? images[1] : images.first;
        if (pick is Map) {
          art = '${pick['url'] ?? ''}';
          if (art.isEmpty) art = null;
        }
      }
      out.add(
        SpotifyTrack(
          id: id,
          name: '${track['name'] ?? 'Titre'}',
          uri: uri,
          artists: artists,
          albumArtUrl: art,
          durationMs: (track['duration_ms'] as num?)?.toInt() ?? 0,
        ),
      );
    }
    return out;
  }

  Future<void> pause() async {
    if (await _shouldUseExternalNestControl()) {
      final ok = await _controlExternalNest('pause');
      if (ok) return;
    }
    try {
      await _ensureToken();
      Future<http.Response> put([String? deviceId]) {
        final uri = Uri.parse('https://api.spotify.com/v1/me/player/pause');
        return http
            .put(
              deviceId == null || deviceId.isEmpty
                  ? uri
                  : uri.replace(queryParameters: {'device_id': deviceId}),
              headers: _authHeaders(),
            )
            .timeout(const Duration(seconds: 12));
      }

      // Cast téléphone → Nest : cible le Nest Salon, pas le smartphone.
      try {
        await _ensureNestIsActiveTarget();
      } catch (_) {}
      final nestId = await _resolveDeviceId(preferActive: true);
      var res = await put(nestId);
      if (res.statusCode >= 300 && res.statusCode != 204) {
        res = await put();
      }
      if (res.statusCode >= 300 && res.statusCode != 204) {
        throw StateError(_spotifyErr(res));
      }
    } catch (_) {
      final ok = await _controlExternalNest('pause');
      if (!ok) rethrow;
    }
  }

  /// [currentlyPlaying] évite un GET /player si l’UI connaît déjà l’état.
  Future<void> playToggle({
    bool? currentlyPlaying,
    String? deviceName,
    String? deviceId,
  }) async {
    // Session Nest hors Spotify Connect : un seul play_pause HA (plus fiable
    // que play/pause séparés avec un état UI parfois en retard).
    if (await _shouldUseExternalNestControl()) {
      final ok = await _controlExternalNest('play_pause');
      if (ok) return;
    }
    final playing = currentlyPlaying ?? (await status()).playing;
    if (playing) {
      await pause();
    } else {
      await play(deviceName: deviceName, deviceId: deviceId);
    }
  }

  Future<void> stop() => pause();

  /// [ratio] 0..1 — volume Spotify Connect sur l’enceinte active / Nest.
  Future<void> setVolume(double ratio) async {
    final level = ratio.clamp(0.0, 1.0);
    if (await _shouldUseExternalNestControl()) {
      final ok = await _controlExternalNest('volume', volume: level);
      if (ok) return;
    }
    try {
      await _ensureToken();
      final percent = (level * 100).round();
      Future<http.Response> put([String? deviceId]) {
        final params = <String, String>{'volume_percent': '$percent'};
        if (deviceId != null && deviceId.isNotEmpty) {
          params['device_id'] = deviceId;
        }
        return http
            .put(
              Uri.parse('https://api.spotify.com/v1/me/player/volume')
                  .replace(queryParameters: params),
              headers: _authHeaders(),
            )
            .timeout(const Duration(seconds: 12));
      }

      try {
        await _ensureNestIsActiveTarget();
      } catch (_) {}
      final nest = await _resolveDeviceId(preferActive: true);
      var res = await put(nest);
      if (res.statusCode >= 300 && res.statusCode != 204) {
        res = await put();
      }
      if (res.statusCode >= 300 && res.statusCode != 204) {
        throw StateError(_spotifyErr(res));
      }
    } catch (_) {
      final ok = await _controlExternalNest('volume', volume: level);
      if (!ok) rethrow;
    }
  }

  /// [knownVolume] 0..1 — volume déjà connu (évite un GET /player).
  Future<void> volumeBy(int deltaPercent, {double? knownVolume}) async {
    final current = (((knownVolume ?? (await status()).volume) ?? 0.5) * 100)
        .round();
    await setVolume(((current + deltaPercent).clamp(0, 100)) / 100.0);
  }

  Future<void> next() => _skip('next');

  Future<void> previous() => _skip('previous');

  /// Seek Spotify Connect à [positionMs] (0 = début).
  Future<void> seekTo(int positionMs) async {
    await _ensureToken();
    final pos = positionMs < 0 ? 0 : positionMs;
    Future<http.Response> put([String? deviceId]) {
      final params = <String, String>{'position_ms': '$pos'};
      if (deviceId != null && deviceId.isNotEmpty) {
        params['device_id'] = deviceId;
      }
      return http
          .put(
            Uri.parse('https://api.spotify.com/v1/me/player/seek')
                .replace(queryParameters: params),
            headers: _authHeaders(),
          )
          .timeout(const Duration(seconds: 12));
    }

    try {
      await _ensureNestIsActiveTarget();
    } catch (_) {}
    final nest = await _resolveDeviceId(preferActive: true);
    var res = await put(nest);
    if (res.statusCode >= 300 && res.statusCode != 204) {
      res = await put();
    }
    if (res.statusCode >= 300 && res.statusCode != 204) {
      throw StateError(_spotifyErr(res));
    }
  }

  /// Skip sur le Nest Salon ; fallback lecture active / HA / Cast.
  Future<void> _skip(String action) async {
    final extAction = action == 'next' ? 'next' : 'previous';
    if (await _shouldUseExternalNestControl()) {
      final ok = await _controlExternalNest(extAction);
      if (ok) return;
    }
    try {
      await _ensureToken();
      Future<http.Response> post([String? deviceId]) {
        final uri = Uri.parse('https://api.spotify.com/v1/me/player/$action');
        return http
            .post(
              deviceId == null || deviceId.isEmpty
                  ? uri
                  : uri.replace(queryParameters: {'device_id': deviceId}),
              headers: _authHeaders(),
            )
            .timeout(const Duration(seconds: 12));
      }

      try {
        await _ensureNestIsActiveTarget();
      } catch (_) {}
      final id = await _resolveDeviceId(preferActive: true);
      var res = await post(id);
      if (res.statusCode >= 300 && res.statusCode != 204) {
        res = await post();
      }
      if (res.statusCode >= 300 && res.statusCode != 204) {
        throw StateError(_spotifyErr(res));
      }
    } catch (_) {
      final ok = await _controlExternalNest(extAction);
      if (!ok) rethrow;
    }
  }

  /// Id de l’enceinte à contrôler : Nest Salon configuré en priorité.
  /// (Évite de piloter « chambre » ou le téléphone après un cast.)
  Future<String> _resolveDeviceId({bool preferActive = true}) async {
    if (preferActive) {
      try {
        final active = await _activeSpeakerFromPlayer();
        if (active != null && _nameLooksLikeConfiguredNest(active.name)) {
          await _remember(active.id, nameHint: active.name);
          return active.id;
        }
      } catch (_) {}
    }
    final remembered = config.spotifyNestDeviceId.trim();
    if (remembered.isNotEmpty) {
      _deviceId = remembered;
      return remembered;
    }
    final cached = _deviceId?.trim() ?? '';
    if (cached.isNotEmpty) return cached;
    final found = await _findNestDeviceWithWake();
    await _remember(found.id, nameHint: found.name);
    return found.id;
  }

  /// Si la lecture est sur téléphone / PC, bascule vers le Nest Salon.
  Future<void> _ensureNestIsActiveTarget() async {
    try {
      final active = await _activeSpeakerFromPlayer();
      if (active != null && _nameLooksLikeConfiguredNest(active.name)) {
        await _remember(active.id, nameHint: active.name);
        return;
      }
    } catch (_) {}
    final nest = await _findNestDeviceWithWake();
    await _transferTo(nest.id, play: true);
    await _remember(nest.id, nameHint: nest.name);
  }

  /// Enceinte déjà en lecture / pause sur le compte Spotify (pas téléphone / PC).
  Future<_SpotifyDevice?> _activeSpeakerFromPlayer() async {
    final res = await http
        .get(
          Uri.parse('https://api.spotify.com/v1/me/player'),
          headers: _authHeaders(),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode == 204 || res.body.trim().isEmpty) return null;
    if (res.statusCode >= 300) return null;
    final map = jsonDecode(res.body) as Map<String, dynamic>;
    final deviceRaw = map['device'];
    if (deviceRaw is! Map) return null;
    final device = Map<String, dynamic>.from(deviceRaw);
    final id = '${device['id'] ?? ''}'.trim();
    final type = '${device['type'] ?? ''}';
    final name = '${device['name'] ?? ''}'.trim();
    if (id.isEmpty || !_isSpeakerType(type)) return null;
    return _SpotifyDevice(
      id: id,
      name: name.isEmpty ? deviceName : name,
      type: type,
      active: device['is_active'] == true || map['is_playing'] == true,
    );
  }

  Future<NestPlayback> status() async {
    // HA seulement si session externe connue, sinon probe lent (45 s).
    // Évite de lancer python3 à chaque poll musique (frein Pi).
    final external = await _statusExternalNestCached();
    if (external != null && (external.playing || external.hasTrack)) {
      NestPlayback? spotify;
      if (isConfigured) {
        try {
          spotify = await _spotifyStatusOnly();
        } catch (_) {}
      }
      if (spotify != null &&
          spotify.onNest &&
          _nameLooksLikeConfiguredNest(spotify.deviceName ?? '')) {
        _lastOkPlayback = spotify;
        return spotify;
      }
      _lastOkPlayback = external;
      return external;
    }
    if (_lastOkPlayback?.usesExternalNestControl == true &&
        (_lastOkPlayback?.hasTrack != true) &&
        (_lastOkPlayback?.playing != true)) {
      _lastOkPlayback = null;
    }

    if (!isConfigured) {
      return NestPlayback(
        playing: false,
        deviceName: deviceName,
        error: 'Connecte Spotify sur :8080 (Premium requis)',
      );
    }
    final limitedUntil = _rateLimitedUntil;
    if (limitedUntil != null && DateTime.now().isBefore(limitedUntil)) {
      return _lastOkPlayback ??
          NestPlayback(playing: false, deviceName: deviceName);
    }
    try {
      final ok = await _spotifyStatusOnly();
      _lastOkPlayback = ok;
      return ok;
    } catch (e) {
      return NestPlayback(
        playing: false,
        deviceName: deviceName,
        error: '$e'.replaceFirst('Bad state: ', ''),
      );
    }
  }

  Future<NestPlayback?> _statusExternalNestCached() async {
    final preferExt = _preferExternalNestControl;
    final now = DateTime.now();
    final checked = _haStatusCheckedAt;
    final age = checked == null ? null : now.difference(checked);
    if (preferExt) {
      if (age != null && age < _haActiveTtl) {
        return _haStatusCache;
      }
    } else {
      if (age != null && age < _haIdleProbe) {
        return _haStatusCache;
      }
    }
    final ha = await _statusFromHa();
    _haStatusCache = ha;
    _haStatusCheckedAt = now;
    return ha;
  }

  /// Statut Spotify seul (sans fallback HA/Cast).
  Future<NestPlayback> _spotifyStatusOnly() async {
    await _ensureToken();
    final res = await http
        .get(
          Uri.parse('https://api.spotify.com/v1/me/player'),
          headers: _authHeaders(),
        )
        .timeout(const Duration(seconds: 12));
    if (res.statusCode == 204 || res.body.trim().isEmpty) {
      _rateLimitBackoffSec = 8;
      return NestPlayback(playing: false, deviceName: deviceName);
    }
    if (res.statusCode == 429) {
      final retryHdr = res.headers['retry-after'];
      final retrySec = int.tryParse(retryHdr ?? '') ?? _rateLimitBackoffSec;
      _rateLimitedUntil =
          DateTime.now().add(Duration(seconds: retrySec.clamp(5, 180)));
      _rateLimitBackoffSec = (_rateLimitBackoffSec * 2).clamp(8, 120);
      final prev = _lastOkPlayback;
      if (prev != null) return prev.copyWith(clearError: true);
      return NestPlayback(
        playing: false,
        deviceName: deviceName,
        error: 'Spotify temporairement limité — réessaie dans un instant',
      );
    }
    if (res.statusCode >= 300) {
      throw StateError(_spotifyErr(res));
    }
    _rateLimitBackoffSec = 8;
    _rateLimitedUntil = null;
    final map = jsonDecode(res.body) as Map<String, dynamic>;
    final itemRaw = map['item'];
    final item =
        itemRaw is Map ? Map<String, dynamic>.from(itemRaw) : null;
    final artists = (item?['artists'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map((a) => '${a['name'] ?? ''}')
        .where((s) => s.isNotEmpty)
        .join(', ');
    final deviceRaw = map['device'];
    final device =
        deviceRaw is Map ? Map<String, dynamic>.from(deviceRaw) : null;
    final activeName = '${device?['name'] ?? ''}'.trim().isEmpty
        ? deviceName
        : '${device?['name']}';
    final activeId = '${device?['id'] ?? ''}';
    final activeType = '${device?['type'] ?? ''}';
    final onNest = activeId.isNotEmpty && _isSpeakerType(activeType);
    if (onNest) {
      unawaited(_remember(activeId, nameHint: activeName));
    }
    final volPct = device?['volume_percent'];
    final volume = volPct is num ? (volPct.toDouble() / 100.0) : null;
    final album = item?['album'] as Map<String, dynamic>?;
    final images = album?['images'] as List<dynamic>? ?? const [];
    String? art;
    if (images.isNotEmpty) {
      final pick = images.length > 1 ? images[1] : images.first;
      if (pick is Map) art = '${pick['url'] ?? ''}';
      if (art != null && art.isEmpty) art = null;
    }
    final progress = map['progress_ms'];
    final duration = item?['duration_ms'];
    final albumName = '${album?['name'] ?? ''}'.trim();
    final trackId = '${item?['id'] ?? ''}'.trim();
    return NestPlayback(
      playing: map['is_playing'] == true,
      title: item?['name'] as String?,
      artist: artists.isEmpty ? null : artists,
      album: albumName.isEmpty ? null : albumName,
      trackId: trackId.isEmpty ? null : trackId,
      deviceName: activeName,
      volume: volume,
      albumArtUrl: art,
      progressMs: progress is num ? progress.toInt() : null,
      durationMs: duration is num ? duration.toInt() : null,
      onNest: onNest,
      controlVia: 'spotify',
    );
  }

  Future<void> _ensureToken() async {
    if (!isConfigured) {
      throw StateError('Spotify non configuré — ouvre http://…:8080');
    }
    final now = DateTime.now();
    if (_accessToken != null &&
        _tokenExpiry != null &&
        _tokenExpiry!.isAfter(now.add(const Duration(seconds: 60)))) {
      return;
    }
    final basic = base64.encode(
      utf8.encode(
        '${config.spotifyClientId.trim()}:${config.spotifyClientSecret.trim()}',
      ),
    );
    final res = await http
        .post(
          Uri.parse('https://accounts.spotify.com/api/token'),
          headers: {
            'Authorization': 'Basic $basic',
            'Content-Type': 'application/x-www-form-urlencoded',
          },
          body: {
            'grant_type': 'refresh_token',
            'refresh_token': config.spotifyRefreshToken.trim(),
          },
        )
        .timeout(const Duration(seconds: 15));
    if (res.statusCode >= 300) {
      throw StateError('Token Spotify: ${_spotifyErr(res)}');
    }
    final map = jsonDecode(res.body) as Map<String, dynamic>;
    _accessToken = map['access_token'] as String?;
    final expires = (map['expires_in'] as num?)?.toInt() ?? 3600;
    _tokenExpiry = now.add(Duration(seconds: expires));
    if (_accessToken == null || _accessToken!.isEmpty) {
      throw StateError('Token Spotify vide');
    }
  }

  Future<void> _transferTo(String deviceId, {required bool play}) async {
    final t = await http
        .put(
          Uri.parse('https://api.spotify.com/v1/me/player'),
          headers: _authHeaders(),
          body: jsonEncode({
            'device_ids': [deviceId],
            'play': play,
          }),
        )
        .timeout(const Duration(seconds: 12));
    if (t.statusCode >= 300 && t.statusCode != 204) {
      throw StateError('Transfert Nest: ${_spotifyErr(t)}');
    }
    _deviceId = deviceId;
  }

  /// Secondes restantes avant expiry du token (min 60).
  int get _tokenExpiresIn {
    if (_tokenExpiry == null) return 3600;
    final s = _tokenExpiry!.difference(DateTime.now()).inSeconds;
    return s < 60 ? 3600 : s;
  }

  /// Trouve l’enceinte à cibler : lecture active → nom → id mémorisé → seule enceinte.
  /// Pas de réveil Cast (évite TV / Chromecast parasites).
  Future<_SpotifyDevice> _findNestDeviceWithWake({
    String? preferredName,
    String? preferredId,
  }) async {
    final rawPreferred = (preferredName ?? '').trim();
    final wantName =
        rawPreferred.isEmpty ? deviceName : rawPreferred;

    final explicitId = (preferredId ?? '').trim();
    final rememberedId = config.spotifyNestDeviceId.trim();
    // Id explicite, sinon dernier Nest mémorisé (contrôle multi-enceintes).
    final wantId = explicitId.isNotEmpty ? explicitId : rememberedId;

    // 0) Lecture déjà en cours / en pause sur une enceinte → on la reprend.
    try {
      final active = await _activeSpeakerFromPlayer();
      if (active != null) {
        await _remember(active.id, nameHint: active.name);
        return active;
      }
    } catch (_) {}

    // 1) Appareil déjà listé par Spotify (lancé à la voix / téléphone).
    try {
      final found = await _findNestDevice(
        forceRefresh: true,
        preferredName: wantName,
      );
      await _remember(found.id, nameHint: found.name);
      return found;
    } catch (_) {}

    // 2) Id mémorisé — transfert si le Nest vient d’être réveillé à la voix.
    if (wantId.isNotEmpty) {
      try {
        await _transferTo(wantId, play: false);
        _deviceId = wantId;
        await _remember(wantId, nameHint: wantName);
        return _SpotifyDevice(id: wantId, name: wantName);
      } catch (_) {}
    }

    throw StateError(
      'Aucune enceinte Nest visible. '
      'Lance Spotify sur le Nest (voix ou téléphone), puis réessaie.',
    );
  }

  Future<void> _remember(String id, {String? nameHint}) async {
    if (id.isEmpty) return;
    // Ne mémorise que le Nest Salon configuré (pas chambre / autre enceinte).
    if (nameHint != null &&
        nameHint.trim().isNotEmpty &&
        !_nameLooksLikeConfiguredNest(nameHint)) {
      return;
    }
    _deviceId = id;
    if (id == config.spotifyNestDeviceId) return;
    final cb = onRememberNestId;
    if (cb != null) {
      try {
        await cb(id, name: nameHint);
      } catch (_) {}
    }
  }

  bool get _preferExternalNestControl =>
      _lastOkPlayback?.usesExternalNestControl == true;

  /// True si le Nest a une session HA/Cast (ex. diffusée depuis le téléphone).
  Future<bool> _shouldUseExternalNestControl() async {
    if (_preferExternalNestControl &&
        (_lastOkPlayback?.playing == true ||
            _lastOkPlayback?.hasTrack == true)) {
      return true;
    }
    try {
      final ha = await _statusFromHa();
      if (ha != null && ha.onNest && (ha.playing || ha.hasTrack)) {
        _lastOkPlayback = ha;
        return true;
      }
    } catch (_) {}
    return false;
  }

  Future<NestPlayback?> _statusFromHa() async {
    final parsed = await _runHaNestCtl(['status', deviceName]);
    if (parsed == null || parsed['ok'] != true) return null;
    final state = '${parsed['state'] ?? ''}'.toLowerCase();
    if (state == 'off' || state == 'unavailable' || state == 'unknown') {
      return null;
    }
    final playing = parsed['playing'] == true;
    var title = '${parsed['title'] ?? ''}'.trim();
    if (_isPhantomMediaTitle(title)) title = '';
    final artist = '${parsed['artist'] ?? ''}'.trim();
    final appName = '${parsed['appName'] ?? ''}'.trim();
    // Ignore Default Media Receiver / Backdrop sans vraie piste.
    if (_isPhantomMediaTitle(appName) && title.isEmpty) {
      return null;
    }
    // Session réelle : piste ou lecture/pause sur une vraie app.
    final onNest = playing ||
        title.isNotEmpty ||
        ((state == 'paused' || state == 'playing' || state == 'buffering') &&
            !_isPhantomMediaTitle(appName) &&
            appName.isNotEmpty);
    if (!onNest) return null;
    return NestPlayback(
      playing: playing,
      title: title.isEmpty ? null : title,
      artist: artist.isEmpty ? null : artist,
      album: '${parsed['album'] ?? ''}'.trim().isEmpty
          ? null
          : '${parsed['album']}'.trim(),
      deviceName: '${parsed['deviceName'] ?? deviceName}'.trim().isEmpty
          ? deviceName
          : '${parsed['deviceName']}'.trim(),
      volume: (parsed['volume'] is num)
          ? (parsed['volume'] as num).toDouble()
          : null,
      albumArtUrl: '${parsed['albumArtUrl'] ?? ''}'.trim().isEmpty
          ? null
          : '${parsed['albumArtUrl']}'.trim(),
      progressMs:
          parsed['progressMs'] is num ? (parsed['progressMs'] as num).toInt() : null,
      durationMs:
          parsed['durationMs'] is num ? (parsed['durationMs'] as num).toInt() : null,
      onNest: true,
      controlVia: 'ha',
    );
  }

  Future<NestPlayback?> _statusFromCast() async {
    final parsed = await _runCastMedia(['status', deviceName]);
    if (parsed == null || parsed['ok'] != true) return null;
    final playing = parsed['playing'] == true;
    var title = '${parsed['title'] ?? ''}'.trim();
    if (_isPhantomMediaTitle(title)) title = '';
    final artist = '${parsed['artist'] ?? ''}'.trim();
    final appName = '${parsed['appName'] ?? ''}'.trim();
    if (_isPhantomMediaTitle(appName) && title.isEmpty) return null;
    final onNest = playing || title.isNotEmpty;
    if (!onNest) return null;
    return NestPlayback(
      playing: playing,
      title: title.isEmpty ? null : title,
      artist: artist.isEmpty ? null : artist,
      album: '${parsed['album'] ?? ''}'.trim().isEmpty
          ? null
          : '${parsed['album']}'.trim(),
      deviceName: '${parsed['deviceName'] ?? deviceName}'.trim().isEmpty
          ? deviceName
          : '${parsed['deviceName']}'.trim(),
      volume: (parsed['volume'] is num)
          ? (parsed['volume'] as num).toDouble()
          : null,
      albumArtUrl: '${parsed['albumArtUrl'] ?? ''}'.trim().isEmpty
          ? null
          : '${parsed['albumArtUrl']}'.trim(),
      progressMs:
          parsed['progressMs'] is num ? (parsed['progressMs'] as num).toInt() : null,
      durationMs:
          parsed['durationMs'] is num ? (parsed['durationMs'] as num).toInt() : null,
      onNest: true,
      controlVia: 'cast',
    );
  }

  Future<bool> _controlExternalNest(
    String action, {
    double? volume,
  }) async {
    // HA d’abord (vérifié + retry dans ha_nest_ctl), Cast seulement si échec.
    final haArgs = <String>[action, deviceName];
    if (action == 'volume' && volume != null) {
      haArgs.add(volume.toStringAsFixed(3));
    }
    final ha = await _runHaNestCtl(haArgs);
    if (ha != null && ha['ok'] == true) {
      // Rafraîchit le cache local pour le prochain clic (évite Spotify en 1er).
      final st = await _statusFromHa();
      if (st != null) _lastOkPlayback = st;
      return true;
    }

    final castArgs = <String>[action, deviceName];
    if (action == 'volume' && volume != null) {
      castArgs.add(volume.toStringAsFixed(3));
    }
    final cast = await _runCastMedia(castArgs);
    if (cast != null && cast['ok'] == true) {
      final st = await _statusFromCast();
      if (st != null) _lastOkPlayback = st;
      return true;
    }
    return false;
  }

  Future<Map<String, dynamic>?> _runHaNestCtl(List<String> args) async {
    final script = await _haNestCtlPath();
    if (script == null) return null;
    try {
      // pause/play vérifient l’état HA (~3 s) + 1 retry éventuel.
      final r = await Process.run(
        '/usr/bin/python3',
        [script, ...args],
      ).timeout(const Duration(seconds: 28));
      return _parseJsonStdout('${r.stdout}');
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> _runCastMedia(List<String> args) async {
    final script = await _wakeScriptPath();
    if (script == null) return null;
    try {
      final r = await Process.run(
        '/usr/bin/python3',
        [script, ...args],
      ).timeout(const Duration(seconds: 25));
      return _parseJsonStdout('${r.stdout}');
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic>? _parseJsonStdout(String out) {
    for (final line in out.trim().split('\n').reversed) {
      final t = line.trim();
      if (!t.startsWith('{')) continue;
      try {
        return jsonDecode(t) as Map<String, dynamic>;
      } catch (_) {}
    }
    return null;
  }

  Future<String?> _haNestCtlPath() async {
    final candidates = <String>[
      '/opt/salon/ha_nest_ctl.py',
      '${File(Platform.resolvedExecutable).parent.path}/ha_nest_ctl.py',
      '${Directory.current.path}/ha_nest_ctl.py',
      '${Directory.current.path}/pi/ha_nest_ctl.py',
    ];
    for (final p in candidates) {
      if (await File(p).exists()) return p;
    }
    return null;
  }

  /// Réveille le Nest (ouvre l'app Spotify Cast + token compte).
  Future<Map<String, dynamic>> _wakeNestViaCast([String? name]) async {
    final script = await _wakeScriptPath();
    if (script == null) {
      throw StateError(
        'Script wake manquant (/opt/salon/wake_spotify_cast.py) — push l’app',
      );
    }
    final target = (name ?? deviceName).trim().isEmpty
        ? deviceName
        : (name ?? deviceName).trim();
    await _ensureToken();
    final args = <String>[
      script,
      target,
      '--token',
      _accessToken ?? '',
      '--expires',
      '$_tokenExpiresIn',
    ];
    final r = await Process.run(
      '/usr/bin/python3',
      args,
    ).timeout(const Duration(seconds: 55));

    final out = '${r.stdout}'.trim();
    final err = '${r.stderr}'.trim();
    Map<String, dynamic>? parsed;
    for (final line in out.split('\n').reversed) {
      final t = line.trim();
      if (t.startsWith('{')) {
        try {
          parsed = jsonDecode(t) as Map<String, dynamic>;
          break;
        } catch (_) {}
      }
    }

    if (r.exitCode == 2) {
      throw StateError(
        'pychromecast manquant — sudo pip3 install --break-system-packages pychromecast',
      );
    }
    if (parsed == null) {
      throw StateError(
        err.isNotEmpty ? err.split('\n').last : 'Réveil Nest: pas de réponse',
      );
    }
    if (parsed['ok'] != true) {
      final avail = parsed['available'];
      final extra = avail is List && avail.isNotEmpty
          ? ' (vus: ${avail.join(", ")})'
          : '';
      throw StateError('${parsed['error'] ?? err}$extra');
    }
    return parsed;
  }

  Future<List<Map<String, dynamic>>> _listCastDevices() async {
    final script = await _wakeScriptPath();
    if (script == null) return const [];
    final r = await Process.run(
      '/usr/bin/python3',
      [script, '--list'],
    ).timeout(const Duration(seconds: 25));
    final out = '${r.stdout}'.trim();
    Map<String, dynamic>? parsed;
    for (final line in out.split('\n').reversed) {
      final t = line.trim();
      if (t.startsWith('{')) {
        try {
          parsed = jsonDecode(t) as Map<String, dynamic>;
          break;
        } catch (_) {}
      }
    }
    if (parsed == null || parsed['ok'] != true) return const [];
    final raw = parsed['devices'];
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  Future<List<_SpotifyDevice>> _listSpotifyDevices() async {
    final res = await http
        .get(
          Uri.parse('https://api.spotify.com/v1/me/player/devices'),
          headers: _authHeaders(),
        )
        .timeout(const Duration(seconds: 12));
    if (res.statusCode >= 300) {
      throw StateError(_spotifyErr(res));
    }
    final map = jsonDecode(res.body) as Map<String, dynamic>;
    return (map['devices'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map((e) => _SpotifyDevice.fromJson(Map<String, dynamic>.from(e)))
        .where((d) => d.id.isNotEmpty)
        .toList();
  }

  Future<Map<String, dynamic>> diagnose() async {
    final out = <String, dynamic>{
      'nestName': deviceName,
      'rememberedDeviceId': config.spotifyNestDeviceId,
      'configured': isConfigured,
    };
    try {
      await _ensureToken();
      out['token'] = 'ok';
      out['tokenExpiresIn'] = _tokenExpiresIn;
    } catch (e) {
      out['token'] = '$e'.replaceFirst('Bad state: ', '');
      return out;
    }
    try {
      final me = await http
          .get(
            Uri.parse('https://api.spotify.com/v1/me'),
            headers: _authHeaders(),
          )
          .timeout(const Duration(seconds: 10));
      out['meHttp'] = me.statusCode;
      if (me.statusCode < 300) {
        final m = jsonDecode(me.body) as Map<String, dynamic>;
        out['spotifyUser'] = '${m['display_name'] ?? ''}'.trim();
        out['spotifyUserId'] = '${m['id'] ?? ''}'.trim();
        out['spotifyProduct'] = '${m['product'] ?? ''}'.trim();
      } else {
        out['meError'] = _spotifyErr(me);
      }
    } catch (e) {
      out['meError'] = '$e'.replaceFirst('Bad state: ', '');
    }
    try {
      final pl = await http
          .get(
            Uri.parse('https://api.spotify.com/v1/me/playlists')
                .replace(queryParameters: {'limit': '50', 'offset': '0'}),
            headers: _authHeaders(),
          )
          .timeout(const Duration(seconds: 15));
      out['playlistsHttp'] = pl.statusCode;
      if (pl.statusCode < 300) {
        final m = jsonDecode(pl.body) as Map<String, dynamic>;
        final items = m['items'] as List<dynamic>? ?? const [];
        var nulls = 0;
        final names = <String>[];
        for (final raw in items) {
          if (raw == null) {
            nulls += 1;
            continue;
          }
          if (raw is Map) {
            final n = '${raw['name'] ?? ''}'.trim();
            if (n.isNotEmpty) names.add(n);
          }
        }
        out['playlistsTotal'] = (m['total'] as num?)?.toInt() ?? names.length;
        out['playlistsPage'] = items.length;
        out['playlistsNull'] = nulls;
        out['playlistsNames'] = names;
        out['playlistsNext'] = '${m['next'] ?? ''}'.trim().isNotEmpty;
      } else {
        out['playlistsError'] = _spotifyErr(pl);
      }
    } catch (e) {
      out['playlistsError'] = '$e'.replaceFirst('Bad state: ', '');
    }
    // Pas de réveil Cast ici (évite TV / Chromecast). Liste Connect seulement.
    try {
      final devices = await _listSpotifyDevices();
      out['devicesHttp'] = 200;
      out['devices'] = devices
          .map(
            (d) => {
              'id': d.id,
              'name': d.name,
              'type': d.type,
              'is_active': d.active,
            },
          )
          .toList();
    } catch (e) {
      out['devicesError'] = '$e'.replaceFirst('Bad state: ', '');
    }
    return out;
  }

  Future<String?> _wakeScriptPath() async {
    final candidates = <String>[
      '/opt/salon/wake_spotify_cast.py',
      '${File(Platform.resolvedExecutable).parent.path}/wake_spotify_cast.py',
      '${Directory.current.path}/wake_spotify_cast.py',
    ];
    for (final p in candidates) {
      if (await File(p).exists()) return p;
    }
    return null;
  }

  Future<_SpotifyDevice> _findNestDevice({
    bool forceRefresh = false,
    String? preferredName,
  }) async {
    final label = (preferredName ?? deviceName).trim().isEmpty
        ? deviceName
        : (preferredName ?? deviceName).trim();
    if (!forceRefresh && _deviceId != null) {
      return _SpotifyDevice(id: _deviceId!, name: label);
    }

    final devices = await _listSpotifyDevices();

    if (devices.isEmpty) {
      throw StateError(
        'Aucun appareil Spotify visible. '
        'Lance Spotify sur une enceinte Nest, puis réessaie.',
      );
    }

    final want = _norm(label);
    final speakers =
        devices.where((d) => _isSpeakerType(d.type)).toList();

    _SpotifyDevice? match;
    // 1) Nom configuré / préféré.
    if (want.isNotEmpty) {
      for (final d in speakers) {
        final n = _norm(d.name);
        if (n == want || n.contains(want) || want.contains(n)) {
          match = d;
          break;
        }
      }
      if (match == null) {
        final words = want.split(RegExp(r'\s+')).where((w) => w.length >= 3);
        for (final d in speakers) {
          final n = _norm(d.name);
          if (words.isNotEmpty && words.every(n.contains)) {
            match = d;
            break;
          }
        }
      }
    }
    // 2) Enceinte déjà active dans Spotify Connect.
    if (match == null) {
      for (final d in speakers) {
        if (d.active) {
          match = d;
          break;
        }
      }
    }
    // 3) Une seule enceinte visible.
    if (match == null && speakers.length == 1) {
      match = speakers.first;
    }
    // 4) Id mémorisé encore présent.
    if (match == null) {
      final remembered = config.spotifyNestDeviceId.trim();
      if (remembered.isNotEmpty) {
        for (final d in speakers) {
          if (d.id == remembered) {
            match = d;
            break;
          }
        }
      }
    }

    if (match == null) {
      final listed = devices
          .map((d) => '${d.name} (${d.type}${d.active ? ', actif' : ''})')
          .join(' · ');
      throw StateError(
        'Aucune enceinte Nest utilisable. Appareils : $listed.',
      );
    }

    _deviceId = match.id;
    await _remember(match.id, nameHint: match.name);
    return match;
  }

  String _norm(String s) => s
      .toLowerCase()
      .replaceAll(RegExp(r'[éèêë]'), 'e')
      .replaceAll(RegExp(r'[àâä]'), 'a')
      .replaceAll(RegExp(r'[ùûü]'), 'u')
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .trim();

  Map<String, String> _authHeaders() => {
        'Authorization': 'Bearer $_accessToken',
        'Content-Type': 'application/json',
      };

  String _spotifyErr(http.Response res) {
    try {
      final map = jsonDecode(res.body) as Map<String, dynamic>;
      final err = map['error'];
      if (err is Map) {
        return '${err['status'] ?? res.statusCode}: ${err['message'] ?? res.body}';
      }
    } catch (_) {}
    return 'HTTP ${res.statusCode}: ${res.body}';
  }
}

class _SpotifyDevice {
  const _SpotifyDevice({
    required this.id,
    required this.name,
    this.type = '',
    this.active = false,
  });

  final String id;
  final String name;
  final String type;
  final bool active;

  factory _SpotifyDevice.fromJson(Map<String, dynamic> j) => _SpotifyDevice(
        id: '${j['id'] ?? ''}',
        name: '${j['name'] ?? ''}',
        type: '${j['type'] ?? ''}',
        active: j['is_active'] == true,
      );
}
