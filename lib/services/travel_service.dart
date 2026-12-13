import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

/// Géocodage + trajet voiture (Nominatim + OSRM, sans clé API).
class TravelService {
  TravelService({
    this.homeLat = 46.6921,
    this.homeLon = 6.7085,
    this.homeLabel = 'Bercher',
    this.marginMinutes = 10,
  });

  final double homeLat;
  final double homeLon;
  final String homeLabel;
  final int marginMinutes;

  static const _ua = 'SalonKiosk/1.0 (family mural; bercher-ch)';

  Future<TravelPlan?> planTo({
    required String location,
    double? geoLat,
    double? geoLon,
    required DateTime arriveBy,
    bool allDay = false,
  }) async {
    final dest = await resolveDestination(
      location: location,
      geoLat: geoLat,
      geoLon: geoLon,
    );
    if (dest == null) return null;

    final route = await drivingRoute(
      fromLat: homeLat,
      fromLon: homeLon,
      toLat: dest.lat,
      toLon: dest.lon,
    );

    DateTime? leaveAt;
    Duration? duration = route?.duration;
    double? meters = route?.meters;

    // Même village / à pied : pas de route utile → départ = marge seule.
    final nearHome = _haversineMeters(homeLat, homeLon, dest.lat, dest.lon) < 350;
    if (nearHome && (duration == null || duration.inSeconds < 90)) {
      duration = Duration.zero;
      meters ??= _haversineMeters(homeLat, homeLon, dest.lat, dest.lon);
    }

    if (!allDay) {
      final travel = duration ?? Duration.zero;
      leaveAt = arriveBy.subtract(travel + Duration(minutes: marginMinutes));
    }

    return TravelPlan(
      destination: dest,
      homeLabel: homeLabel,
      homeLat: homeLat,
      homeLon: homeLon,
      duration: duration,
      distanceMeters: meters,
      leaveAt: leaveAt,
      marginMinutes: marginMinutes,
      allDay: allDay,
      nearHome: nearHome,
    );
  }

  Future<GeoPoint?> resolveDestination({
    required String location,
    double? geoLat,
    double? geoLon,
  }) async {
    if (geoLat != null && geoLon != null) {
      return GeoPoint(
        lat: geoLat,
        lon: geoLon,
        label: location.trim().isEmpty ? 'Lieu' : location.trim(),
      );
    }
    final q = location.trim();
    if (q.isEmpty) return null;
    return geocode(q);
  }

  /// Essaie plusieurs formulations (adresses Google / Outlook).
  Future<GeoPoint?> geocode(String query) async {
    for (final candidate in _queryCandidates(query)) {
      final hit = await _nominatimSearch(candidate);
      if (hit != null) return hit;
      // Nominatim : 1 req/s recommandé.
      await Future<void>.delayed(const Duration(milliseconds: 350));
    }
    final structured = _structuredParts(query);
    if (structured != null) {
      final hit = await _nominatimStructured(structured);
      if (hit != null) return hit;
    }
    return null;
  }

  List<String> _queryCandidates(String raw) {
    final normalized = _normalizeAddress(raw);
    final out = <String>[];
    void add(String s) {
      final t = s.trim();
      if (t.length < 3) return;
      if (!out.contains(t)) out.add(t);
    }

    add(raw);
    add(normalized);

    // Après la première virgule : souvent "rue, CP ville, pays"
    final parts = normalized
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (parts.length >= 2) {
      // saute le nom du lieu (ex. Collège …) → rue + ville
      add(parts.skip(1).join(', '));
      add(parts.last);
      if (parts.length >= 3) {
        add('${parts[parts.length - 2]}, ${parts.last}');
        add(parts.sublist(parts.length - 2).join(', '));
      }
      // rue seule + Suisse
      add('${parts[parts.length >= 2 ? parts.length - 2 : 0]}, Suisse');
    }

    // Extraire "14 Place du Collège, 1038 Bercher"
    final streetCity = RegExp(
      r'(\d+\s+[^,]+),\s*(\d{4})\s+([A-Za-zÀ-ÿ\- ]+)',
      caseSensitive: false,
    ).firstMatch(normalized);
    if (streetCity != null) {
      add(
        '${streetCity.group(1)}, ${streetCity.group(2)} ${streetCity.group(3)}',
      );
      add('${streetCity.group(2)} ${streetCity.group(3)}, Suisse');
      add('${streetCity.group(1)}, ${streetCity.group(3)}, Suisse');
    }

    final cp = RegExp(r'\b(\d{4})\s+([A-Za-zÀ-ÿ\- ]+)\b').firstMatch(normalized);
    if (cp != null) {
      add('${cp.group(1)} ${cp.group(2)}, Suisse');
      add('${cp.group(2)}, Suisse');
    }

    return out.take(8).toList();
  }

  static String _normalizeAddress(String raw) {
    var s = raw
        .replaceAll('–', '-')
        .replaceAll('—', '-')
        .replaceAll('’', "'")
        .replaceAll('´', "'");
    const replacements = {
      r'\bPl\.': 'Place',
      r'\bAv\.': 'Avenue',
      r'\bBd\.': 'Boulevard',
      r'\bRte\.': 'Route',
      r'\bCh\.': 'Chemin',
      r'\bSt\.': 'Saint',
      r'\bSte\.': 'Sainte',
    };
    for (final e in replacements.entries) {
      s = s.replaceAll(RegExp(e.key, caseSensitive: false), e.value);
    }
    return s.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  ({String street, String city, String postalcode, String country})?
      _structuredParts(String raw) {
    final n = _normalizeAddress(raw);
    final m = RegExp(
      r'(\d+\s+[^,]+),\s*(\d{4})\s+([A-Za-zÀ-ÿ\- ]+)',
      caseSensitive: false,
    ).firstMatch(n);
    if (m == null) return null;
    return (
      street: m.group(1)!.trim(),
      postalcode: m.group(2)!.trim(),
      city: m.group(3)!.trim(),
      country: 'Switzerland',
    );
  }

  Future<GeoPoint?> _nominatimSearch(String query) async {
    final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
      'q': query,
      'format': 'json',
      'limit': '1',
      'addressdetails': '0',
    });
    return _parseNominatim(uri);
  }

  Future<GeoPoint?> _nominatimStructured(
    ({String street, String city, String postalcode, String country}) p,
  ) async {
    final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
      'street': p.street,
      'city': p.city,
      'postalcode': p.postalcode,
      'country': p.country,
      'format': 'json',
      'limit': '1',
    });
    return _parseNominatim(uri);
  }

  Future<GeoPoint?> _parseNominatim(Uri uri) async {
    try {
      final res = await http
          .get(uri, headers: {'User-Agent': _ua, 'Accept': 'application/json'})
          .timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) return null;
      final list = jsonDecode(res.body);
      if (list is! List || list.isEmpty) return null;
      final first = list.first;
      if (first is! Map) return null;
      final lat = double.tryParse('${first['lat']}');
      final lon = double.tryParse('${first['lon']}');
      if (lat == null || lon == null) return null;
      final display = '${first['display_name'] ?? ''}'.trim();
      return GeoPoint(
        lat: lat,
        lon: lon,
        label: display.isEmpty ? uri.queryParameters['q'] ?? 'Lieu' : display,
      );
    } catch (_) {
      return null;
    }
  }

  Future<({Duration duration, double meters})?> drivingRoute({
    required double fromLat,
    required double fromLon,
    required double toLat,
    required double toLon,
  }) async {
    final path = '/route/v1/driving/$fromLon,$fromLat;$toLon,$toLat';
    final uri = Uri.https('router.project-osrm.org', path, {
      'overview': 'false',
      'steps': 'false',
    });
    try {
      final res = await http
          .get(uri, headers: {'User-Agent': _ua})
          .timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) return null;
      final map = jsonDecode(res.body);
      if (map is! Map) return null;
      final routes = map['routes'];
      if (routes is! List || routes.isEmpty) return null;
      final r0 = routes.first;
      if (r0 is! Map) return null;
      final seconds = (r0['duration'] as num?)?.toDouble();
      final meters = (r0['distance'] as num?)?.toDouble();
      if (seconds == null || meters == null) return null;
      return (
        duration: Duration(seconds: seconds.round()),
        meters: meters,
      );
    } catch (_) {
      return null;
    }
  }

  static double _haversineMeters(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const r = 6371000.0;
    final p1 = lat1 * math.pi / 180;
    final p2 = lat2 * math.pi / 180;
    final dLat = (lat2 - lat1) * math.pi / 180;
    final dLon = (lon2 - lon1) * math.pi / 180;
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(p1) * math.cos(p2) * math.sin(dLon / 2) * math.sin(dLon / 2);
    return 2 * r * math.asin(math.sqrt(a));
  }

  /// Carte statique OSM (départ + arrivée), zoom adapté à la distance.
  static String staticMapUrl({
    required double homeLat,
    required double homeLon,
    required double destLat,
    required double destLon,
    int width = 900,
    int height = 320,
  }) {
    final meters = _haversineMeters(homeLat, homeLon, destLat, destLon);
    final zoom = meters < 400
        ? 16
        : meters < 2000
            ? 14
            : meters < 15000
                ? 12
                : 10;
    final midLat = (homeLat + destLat) / 2;
    final midLon = (homeLon + destLon) / 2;
    final markers =
        '$homeLat,$homeLon,lightblue1|$destLat,$destLon,red-pushpin';
    return Uri.https('staticmap.openstreetmap.de', '/staticmap.php', {
      'center': '$midLat,$midLon',
      'zoom': '$zoom',
      'size': '${width}x$height',
      'maptype': 'mapnik',
      'markers': markers,
    }).toString();
  }
}

class GeoPoint {
  const GeoPoint({
    required this.lat,
    required this.lon,
    required this.label,
  });

  final double lat;
  final double lon;
  final String label;
}

class TravelPlan {
  const TravelPlan({
    required this.destination,
    required this.homeLabel,
    required this.homeLat,
    required this.homeLon,
    required this.duration,
    required this.distanceMeters,
    required this.leaveAt,
    required this.marginMinutes,
    required this.allDay,
    this.nearHome = false,
  });

  final GeoPoint destination;
  final String homeLabel;
  final double homeLat;
  final double homeLon;
  final Duration? duration;
  final double? distanceMeters;
  final DateTime? leaveAt;
  final int marginMinutes;
  final bool allDay;
  final bool nearHome;

  String get mapUrl => TravelService.staticMapUrl(
        homeLat: homeLat,
        homeLon: homeLon,
        destLat: destination.lat,
        destLon: destination.lon,
      );

  String get durationLabel {
    final d = duration;
    if (d == null) return '—';
    if (d.inSeconds < 60) return nearHome ? 'Sur place' : '< 1 min';
    final m = d.inMinutes;
    if (m < 60) return '$m min';
    final h = m ~/ 60;
    final r = m % 60;
    return r == 0 ? '${h}h' : '${h}h ${r.toString().padLeft(2, '0')}';
  }

  String get distanceLabel {
    final m = distanceMeters;
    if (m == null) return '—';
    if (m < 1000) return '${m.round()} m';
    return '${(m / 1000).toStringAsFixed(m >= 10000 ? 0 : 1)} km';
  }
}
