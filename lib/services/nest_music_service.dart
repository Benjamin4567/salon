import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models.dart';

class NestPlayback {
  const NestPlayback({
    required this.playing,
    this.title,
    this.artist,
    this.deviceName,
    this.error,
    this.volume,
    this.albumArtUrl,
    this.progressMs,
    this.durationMs,
    this.onNest = false,
    this.viaCast = false,
  });

  final bool playing;
  final String? title;
  final String? artist;
  final String? deviceName;
  final String? error;

  /// Volume Spotify 0..1 (null si inconnu).
  final double? volume;

  /// URL cover album (Spotify CDN).
  final String? albumArtUrl;

  /// Progression piste (ms).
  final int? progressMs;
  final int? durationMs;

  /// True si l’appareil actif matche le Nest configuré.
  final bool onNest;

  /// True si lecture vue / pilotée via Google Cast (autre compte Spotify, etc.).
  final bool viaCast;

  bool get hasTrack => (title ?? '').trim().isNotEmpty;

  String get displayTitle {
    final t = (title ?? '').trim();
    final a = (artist ?? '').trim();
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
    String? deviceName,
    String? error,
    double? volume,
    String? albumArtUrl,
    int? progressMs,
    int? durationMs,
    bool? onNest,
    bool clearError = false,
    bool clearTrack = false,
  }) {
    return NestPlayback(
      playing: playing ?? this.playing,
      title: clearTrack ? null : (title ?? this.title),
      artist: clearTrack ? null : (artist ?? this.artist),
      deviceName: deviceName ?? this.deviceName,
      error: clearError ? null : (error ?? this.error),
      volume: clearTrack ? null : (volume ?? this.volume),
      albumArtUrl: clearTrack ? null : (albumArtUrl ?? this.albumArtUrl),
      progressMs: clearTrack ? null : (progressMs ?? this.progressMs),
      durationMs: clearTrack ? null : (durationMs ?? this.durationMs),
      onNest: onNest ?? this.onNest,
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

/// Contrôle Spotify (Premium) → Nest / enceinte Connect « Salon ».
class NestMusicService {
  NestMusicService(this.config, {this.onRememberNestId});

  AppConfig config;
  String? _accessToken;
  DateTime? _tokenExpiry;
  String? _deviceId;

  /// Persiste l'id Spotify Connect (+ nom) du Nest quand on le voit / choisit.
  final Future<void> Function(String deviceId, {String? name})? onRememberNestId;
  /// Nest Cast actif (peut différer du nestDeviceName configuré).
  String? _castHost;
  String? _castUuid;
  String? _castName;

  /// Dernier statut piloté via Cast (autre compte / diffusion téléphone).
  bool _viaCast = false;

  DateTime? _lastCastProbe;

  String get _castTargetName =>
      (_castName ?? '').trim().isNotEmpty ? _castName!.trim() : deviceName;


  /// Évite d’empiler les probes Cast pendant une action.
  bool _castProbeRunning = false;

  static const _pcTypes = {
    'Computer',
    'Smartphone',
    'Tablet',
  };

  void updateConfig(AppConfig next) {
    config = next;
    _accessToken = null;
    _tokenExpiry = null;
    _deviceId = null;
  }

  String get deviceName => config.nestDeviceName.trim().isEmpty
      ? 'Salon'
      : config.nestDeviceName.trim();

  bool get controlViaCast => _viaCast;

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
    // Déjà une lecture Cast (Ok Google / téléphone / autre Nest) → s’y brancher.
    try {
      final existing = await _castStatus().timeout(const Duration(seconds: 18));
      if (existing != null && (existing.playing || existing.hasTrack)) {
        _viaCast = true;
        return;
      }
    } catch (_) {}

    _viaCast = false;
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
    if (_viaCast) {
      await _castControl('play');
      return;
    }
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
  }

  /// Lance une playlist (et optionnellement une piste dedans) sur le Nest.
  Future<void> playPlaylist(
    String playlistUri, {
    String? trackUri,
    String? deviceName,
    String? deviceId,
  }) async {
    _viaCast = false;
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
    _viaCast = false;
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
    _viaCast = false;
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
  Future<List<SpotifyPlaylist>> fetchPlaylists({
    int limit = 50,
    bool applyVisibilityFilter = true,
  }) async {
    await _ensureToken();
    final out = <SpotifyPlaylist>[];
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
      }
    } catch (_) {}

    final res = await http
        .get(
          Uri.parse('https://api.spotify.com/v1/me/playlists').replace(
            queryParameters: {
              'limit': '${limit.clamp(1, 50)}',
            },
          ),
          headers: _authHeaders(),
        )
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
    final items = map['items'] as List<dynamic>? ?? const [];
    for (final raw in items) {
      if (raw is! Map) continue;
      final m = Map<String, dynamic>.from(raw);
      final id = '${m['id'] ?? ''}';
      final uri = '${m['uri'] ?? ''}';
      if (id.isEmpty || uri.isEmpty) continue;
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
      out.add(
        SpotifyPlaylist(
          id: id,
          name: '${m['name'] ?? 'Playlist'}',
          uri: uri,
          imageUrl: art,
          trackCount: trackCount,
          canBrowse: owned,
        ),
      );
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
    if (_viaCast) {
      await _castControl('pause');
      return;
    }
    try {
      await _ensureToken();
      final nestId = await _resolveDeviceId();
      final res = await http
          .put(
            Uri.parse('https://api.spotify.com/v1/me/player/pause').replace(
              queryParameters: {'device_id': nestId},
            ),
            headers: _authHeaders(),
          )
          .timeout(const Duration(seconds: 12));
      if (res.statusCode >= 300 && res.statusCode != 204) {
        // Device peut être périmé — refresh + retry.
        final nest = await _findNestDevice(forceRefresh: true);
        final retry = await http
            .put(
              Uri.parse('https://api.spotify.com/v1/me/player/pause').replace(
                queryParameters: {'device_id': nest.id},
              ),
              headers: _authHeaders(),
            )
            .timeout(const Duration(seconds: 12));
        if (retry.statusCode >= 300 && retry.statusCode != 204) {
          throw StateError(_spotifyErr(retry));
        }
      }
    } catch (_) {
      // Autre compte sur le Nest → Cast.
      await _castControl('pause');
      _viaCast = true;
    }
  }

  /// [currentlyPlaying] évite un GET /player si l’UI connaît déjà l’état.
  Future<void> playToggle({
    bool? currentlyPlaying,
    String? deviceName,
    String? deviceId,
  }) async {
    if (_viaCast) {
      await _castControl('play_pause');
      return;
    }
    final playing = currentlyPlaying ?? (await status()).playing;
    if (playing) {
      await pause();
    } else {
      try {
        await play(deviceName: deviceName, deviceId: deviceId);
      } catch (_) {
        await _castControl('play');
        _viaCast = true;
      }
    }
  }

  Future<void> stop() async {
    if (_viaCast) {
      await _castControl('stop');
      return;
    }
    await pause();
  }

  /// [ratio] 0..1 — volume Spotify Connect sur le Nest.
  Future<void> setVolume(double ratio) async {
    final percent = (ratio.clamp(0.0, 1.0) * 100).round();
    if (_viaCast) {
      await _castControl('volume', value: percent.toDouble());
      return;
    }
    try {
      await _ensureToken();
      final nest = await _resolveDeviceId();
      final res = await http
          .put(
            Uri.parse('https://api.spotify.com/v1/me/player/volume').replace(
              queryParameters: {
                'volume_percent': '$percent',
                'device_id': nest,
              },
            ),
            headers: _authHeaders(),
          )
          .timeout(const Duration(seconds: 12));
      if (res.statusCode >= 300 && res.statusCode != 204) {
        throw StateError(_spotifyErr(res));
      }
    } catch (_) {
      await _castControl('volume', value: percent.toDouble());
      _viaCast = true;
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

  /// Skip sans transfert systématique (plus rapide si déjà sur le Nest).
  Future<void> _skip(String action) async {
    if (_viaCast) {
      await _castControl(action == 'next' ? 'next' : 'previous');
      return;
    }
    try {
      await _ensureToken();
      final id = await _resolveDeviceId();
      Future<http.Response> post(String deviceId) => http
          .post(
            Uri.parse('https://api.spotify.com/v1/me/player/$action').replace(
              queryParameters: {'device_id': deviceId},
            ),
            headers: _authHeaders(),
          )
          .timeout(const Duration(seconds: 12));

      var res = await post(id);
      if (res.statusCode >= 300 && res.statusCode != 204) {
        final nest = await _findNestDevice(forceRefresh: true);
        await _transferTo(nest.id, play: false);
        res = await post(nest.id);
      }
      if (res.statusCode >= 300 && res.statusCode != 204) {
        throw StateError(_spotifyErr(res));
      }
    } catch (_) {
      await _castControl(action == 'next' ? 'next' : 'previous');
      _viaCast = true;
    }
  }

  /// Id Nest en cache / mémorisé, sinon lookup.
  Future<String> _resolveDeviceId() async {
    final cached = _deviceId?.trim() ?? '';
    if (cached.isNotEmpty) return cached;
    final remembered = config.spotifyNestDeviceId.trim();
    if (remembered.isNotEmpty) {
      _deviceId = remembered;
      return remembered;
    }
    return (await _findNestDevice()).id;
  }

  Future<NestPlayback> status() async {
    NestPlayback? spotify;
    if (isConfigured) {
      try {
        await _ensureToken();
        final res = await http
            .get(
              Uri.parse('https://api.spotify.com/v1/me/player'),
              headers: _authHeaders(),
            )
            .timeout(const Duration(seconds: 12));
        if (res.statusCode == 204 || res.body.trim().isEmpty) {
          spotify = NestPlayback(
            playing: false,
            deviceName: deviceName,
          );
        } else if (res.statusCode >= 300) {
          spotify = NestPlayback(
            playing: false,
            deviceName: deviceName,
            error: _spotifyErr(res),
          );
        } else {
          final map = jsonDecode(res.body) as Map<String, dynamic>;
          final itemRaw = map['item'];
          final item = itemRaw is Map
              ? Map<String, dynamic>.from(itemRaw)
              : null;
          final artists = (item?['artists'] as List<dynamic>? ?? const [])
              .whereType<Map>()
              .map((a) => '${a['name'] ?? ''}')
              .where((s) => s.isNotEmpty)
              .join(', ');
          final deviceRaw = map['device'];
          final device = deviceRaw is Map
              ? Map<String, dynamic>.from(deviceRaw)
              : null;
          final activeName = '${device?['name'] ?? ''}'.trim().isEmpty
              ? deviceName
              : '${device?['name']}';
          final activeId = '${device?['id'] ?? ''}';
          final activeType = '${device?['type'] ?? ''}';
          final onNest = activeId.isNotEmpty && _isNestName(activeName);
          // Mémorise toute enceinte Connect (pas le téléphone).
          if (activeId.isNotEmpty && !_pcTypes.contains(activeType)) {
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
          spotify = NestPlayback(
            playing: map['is_playing'] == true,
            title: item?['name'] as String?,
            artist: artists.isEmpty ? null : artists,
            deviceName: activeName,
            volume: volume,
            albumArtUrl: art,
            progressMs: progress is num ? progress.toInt() : null,
            durationMs: duration is num ? duration.toInt() : null,
            onNest: onNest,
          );
        }
      } catch (e) {
        spotify = NestPlayback(
          playing: false,
          deviceName: deviceName,
          error: _friendlyPlaybackError(e),
        );
      }
    } else {
      spotify = const NestPlayback(
        playing: false,
        error: 'Connecte Spotify sur :8080 (Premium requis)',
      );
    }

    // Compte Spotify du Pi actif sur le Nest → API Web.
    if (spotify.onNest && (spotify.playing || spotify.hasTrack)) {
      _viaCast = false;
      return spotify;
    }

    // Cast : n’importe quel Google Cast qui joue (Salon, Chambre, téléphone…).
    final now = DateTime.now();
    final due = _lastCastProbe == null ||
        now.difference(_lastCastProbe!) >=
            Duration(seconds: _viaCast ? 3 : 5);
    if (_viaCast || due) {
      _lastCastProbe = now;
      try {
        final cast = await _castStatus().timeout(
          const Duration(seconds: 18),
        );
        if (cast != null && (cast.playing || cast.hasTrack)) {
          _viaCast = true;
          return cast;
        }
      } catch (_) {}
      if (_viaCast) {
        _viaCast = false;
        _castHost = null;
        _castUuid = null;
      }
    }

    return spotify;
  }

  void _rememberCastTarget(Map<String, dynamic> map) {
    final host = '${map['host'] ?? ''}'.trim();
    final uuid = '${map['uuid'] ?? ''}'.trim();
    final name = '${map['name'] ?? ''}'.trim();
    if (host.isNotEmpty) _castHost = host;
    if (uuid.isNotEmpty) _castUuid = uuid;
    if (name.isNotEmpty) _castName = name;
  }

  Future<NestPlayback?> _castStatus() async {
    if (_castProbeRunning) return null;
    _castProbeRunning = true;
    try {
      // En session Cast : host rapide. Sinon scan toutes les enceintes
      // (Ok Google / cast téléphone / Nest autre que « Salon »).
      final map = await _runCastJson(
        [
          '--status',
          deviceName,
          if (_viaCast && (_castHost ?? '').isNotEmpty) ...[
            '--host',
            _castHost!,
          ],
          if (_viaCast && (_castUuid ?? '').isNotEmpty) ...[
            '--uuid',
            _castUuid!,
          ],
        ],
        timeout: const Duration(seconds: 20),
      );
      if (map['ok'] != true) return null;
      final playing = map['playing'] == true;
      final title = '${map['title'] ?? ''}'.trim();
      final artist = '${map['artist'] ?? ''}'.trim();
      final statusText = '${map['statusText'] ?? ''}'.trim();
      // Idle Spotify (app ouverte, pas de lecture) → ignorer.
      if (!playing && title.isEmpty) return null;
      var shownTitle = title;
      if (shownTitle.isEmpty && statusText.isNotEmpty && statusText != 'Spotify') {
        shownTitle = statusText.contains(':')
            ? statusText.split(':').skip(1).join(':').trim()
            : statusText;
      }
      if (shownTitle.isEmpty && playing) shownTitle = 'Spotify';
      _rememberCastTarget(map);
      final vol = map['volume'];
      final progress = map['progressMs'];
      final duration = map['durationMs'];
      final art = '${map['albumArtUrl'] ?? ''}'.trim();
      final shownName = '${map['name'] ?? _castTargetName}'.trim();
      return NestPlayback(
        playing: playing,
        title: shownTitle.isEmpty ? null : shownTitle,
        artist: artist.isEmpty ? null : artist,
        deviceName: shownName.isEmpty ? deviceName : shownName,
        volume: vol is num ? vol.toDouble() : null,
        albumArtUrl: art.isEmpty ? null : art,
        progressMs: progress is num ? progress.toInt() : null,
        durationMs: duration is num ? duration.toInt() : null,
        onNest: true,
        viaCast: true,
      );
    } catch (_) {
      return null;
    } finally {
      _castProbeRunning = false;
    }
  }

  Future<void> _castControl(String action, {double? value}) async {
    final target = _castTargetName;
    final hostArgs = <String>[
      if ((_castHost ?? '').isNotEmpty) ...['--host', _castHost!],
      if ((_castUuid ?? '').isNotEmpty) ...['--uuid', _castUuid!],
    ];
    final args = action == 'volume' && value != null
        ? <String>[
            '--control',
            'volume',
            '${value.round()}',
            target,
            ...hostArgs,
          ]
        : <String>[
            '--control',
            action,
            target,
            ...hostArgs,
          ];
    final map = await _runCastJson(args);
    if (map['ok'] != true) {
      throw StateError('${map['error'] ?? 'Contrôle Cast échoué'}');
    }
    _rememberCastTarget(map);
    _viaCast = true;
  }

  Future<Map<String, dynamic>> _runCastJson(
    List<String> args, {
    Duration timeout = const Duration(seconds: 28),
  }) async {
    final script = await _wakeScriptPath();
    if (script == null) {
      throw StateError('Script wake manquant (/opt/salon/wake_spotify_cast.py)');
    }
    final r = await Process.run(
      '/usr/bin/python3',
      [script, ...args],
    ).timeout(timeout);
    if (r.exitCode == 2) {
      throw StateError(
        'pychromecast manquant — sudo pip3 install --break-system-packages pychromecast',
      );
    }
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
    if (parsed == null) {
      final err = '${r.stderr}'.trim();
      throw StateError(
        err.isNotEmpty ? err.split('\n').last : 'Cast: pas de réponse',
      );
    }
    return parsed;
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

  /// Trouve le Nest dans Spotify Connect ; sinon réveil Cast ciblé (nom exact).
  Future<_SpotifyDevice> _findNestDeviceWithWake({
    String? preferredName,
    String? preferredId,
  }) async {
    final rawPreferred = (preferredName ?? '').trim();
    final wantName =
        rawPreferred.isEmpty ? deviceName : rawPreferred;

    final explicitId = (preferredId ?? '').trim();
    final rememberedId = config.spotifyNestDeviceId.trim();
    final rememberedMatchesName = rememberedId.isNotEmpty &&
        _norm(config.nestDeviceName) == _norm(wantName);
    final wantId = explicitId.isNotEmpty
        ? explicitId
        : (rememberedMatchesName ? rememberedId : '');

    // 1) Déjà visible dans Spotify Connect.
    try {
      final found = await _findNestDevice(
        forceRefresh: true,
        preferredName: wantName,
      );
      await _remember(found.id, nameHint: found.name);
      return found;
    } catch (_) {}

    // 2) Id mémorisé (Nest réveillé récemment).
    if (wantId.isNotEmpty) {
      try {
        await _transferTo(wantId, play: false);
        _deviceId = wantId;
        await _remember(wantId, nameHint: wantName);
        return _SpotifyDevice(id: wantId, name: wantName);
      } catch (_) {}
    }

    // 3) Réveil Cast uniquement sur le Nest nommé (pas TV / autres Cast).
    try {
      final woke = await _wakeNestViaCast(wantName);
      final castId = '${woke['spotifyDeviceId'] ?? ''}'.trim();
      if (castId.isNotEmpty) {
        await _remember(castId, nameHint: wantName);
        try {
          await _transferTo(castId, play: false);
        } catch (_) {}
        return _SpotifyDevice(id: castId, name: wantName);
      }
    } catch (e) {
      debugPrint('Réveil Cast « $wantName »: $e');
    }

    // 4) Poll Connect après ouverture Spotify Cast sur le Nest (~15 s).
    for (var i = 0; i < 10; i++) {
      await Future<void>.delayed(Duration(milliseconds: 900 + i * 200));
      try {
        final found = await _findNestDevice(
          forceRefresh: true,
          preferredName: wantName,
        );
        await _remember(found.id, nameHint: found.name);
        return found;
      } catch (_) {}
      if (wantId.isNotEmpty) {
        try {
          await _transferTo(wantId, play: false);
          _deviceId = wantId;
          await _remember(wantId, nameHint: wantName);
          return _SpotifyDevice(id: wantId, name: wantName);
        } catch (_) {}
      }
    }

    throw NestNeedsActivation(
      wantName,
      detail: 'Dis « Ok Google, joue Spotify » une fois, puis réessaie',
    );
  }

  /// Ouvre Spotify Cast sur le Nest nommé + injecte le token du compte Pi.
  Future<Map<String, dynamic>> _wakeNestViaCast([String? name]) async {
    final target = (name ?? deviceName).trim().isEmpty
        ? deviceName
        : (name ?? deviceName).trim();
    await _ensureToken();
    final args = <String>[
      target,
      '--token',
      _accessToken ?? '',
      '--expires',
      '$_tokenExpiresIn',
      if ((_castHost ?? '').isNotEmpty &&
          _norm(_castName ?? '') == _norm(target)) ...[
        '--host',
        _castHost!,
      ],
    ];
    final parsed = await _runCastJson(
      args,
      timeout: const Duration(seconds: 55),
    );
    if (parsed['ok'] != true) {
      final avail = parsed['available'];
      final extra = avail is List && avail.isNotEmpty
          ? ' (vus: ${avail.join(", ")})'
          : '';
      throw StateError('${parsed['error'] ?? 'Réveil Nest échoué'}$extra');
    }
    _rememberCastTarget(parsed);
    return parsed;
  }

  Future<void> _remember(String id, {String? nameHint}) async {
    if (id.isEmpty) return;
    _deviceId = id;
    final sameId = id == config.spotifyNestDeviceId;
    final sameName = nameHint == null ||
        nameHint.trim().isEmpty ||
        nameHint.trim() == config.nestDeviceName.trim();
    if (sameId && sameName) return;
    final cb = onRememberNestId;
    if (cb != null) {
      try {
        await cb(id, name: nameHint);
      } catch (_) {}
    }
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
        'Aucun appareil Spotify visible après réveil. '
        'Le Nest « $label » est-il allumé ?',
      );
    }

    final want = _norm(label);
    final speakers = devices.where((d) => !_pcTypes.contains(d.type)).toList();

    _SpotifyDevice? match;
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
    if (match == null && speakers.length == 1) {
      match = speakers.first;
    }

    if (match == null) {
      final listed = devices
          .map((d) => '${d.name} (${d.type}${d.active ? ', actif' : ''})')
          .join(' · ');
      throw StateError(
        'Nest « $label » introuvable. Appareils : $listed.',
      );
    }

    _deviceId = match.id;
    await _remember(match.id, nameHint: match.name);
    return match;
  }

  bool _isNestName(String name) {
    final want = _norm(deviceName);
    final n = _norm(name);
    if (n.isEmpty || want.isEmpty) return false;
    if (n == want || n.contains(want) || want.contains(n)) return true;
    final words = want.split(RegExp(r'\s+')).where((w) => w.length >= 3);
    return words.isNotEmpty && words.every(n.contains);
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

  String _friendlyPlaybackError(Object e) {
    var s = '$e';
    while (s.startsWith('Bad state: ')) {
      s = s.substring('Bad state: '.length);
    }
    final lower = s.toLowerCase();
    if (lower.contains('timeout')) {
      return 'Spotify ne répond pas';
    }
    if (lower.contains('socket') ||
        lower.contains('network') ||
        lower.contains('failed host lookup')) {
      return 'Pas de réseau';
    }
    if (lower.contains('unauthorized') || lower.contains('401')) {
      return 'Reconnecte Spotify sur :8080';
    }
    if (s.length > 80) return 'Musique indisponible';
    return s.isEmpty ? 'Musique indisponible' : s;
  }

  String _spotifyErr(http.Response res) {
    try {
      final map = jsonDecode(res.body) as Map<String, dynamic>;
      final err = map['error'];
      if (err is Map) {
        final code = err['status'] ?? res.statusCode;
        final msg = '${err['message'] ?? ''}'.trim();
        if (code == 401 || code == 403) {
          return 'Reconnecte Spotify sur :8080';
        }
        if (msg.isNotEmpty) return msg;
      }
    } catch (_) {}
    if (res.statusCode == 401 || res.statusCode == 403) {
      return 'Reconnecte Spotify sur :8080';
    }
    return 'Spotify indisponible (${res.statusCode})';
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
