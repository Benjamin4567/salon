import 'dart:convert';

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

  static const _ua = 'SalonKiosk/1.0 (family mural; bercher)';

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
    if (route == null) {
      return TravelPlan(
        destination: dest,
        homeLabel: homeLabel,
        homeLat: homeLat,
        homeLon: homeLon,
        duration: null,
        distanceMeters: null,
        leaveAt: null,
        marginMinutes: marginMinutes,
        allDay: allDay,
      );
    }

    DateTime? leaveAt;
    if (!allDay) {
      leaveAt = arriveBy.subtract(
        route.duration + Duration(minutes: marginMinutes),
      );
    }

    return TravelPlan(
      destination: dest,
      homeLabel: homeLabel,
      homeLat: homeLat,
      homeLon: homeLon,
      duration: route.duration,
      distanceMeters: route.meters,
      leaveAt: leaveAt,
      marginMinutes: marginMinutes,
      allDay: allDay,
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

  Future<GeoPoint?> geocode(String query) async {
    final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
      'q': query,
      'format': 'json',
      'limit': '1',
      'countrycodes': 'ch,fr,de,it,at,li',
    });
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
      final display = '${first['display_name'] ?? query}'.trim();
      return GeoPoint(lat: lat, lon: lon, label: display);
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
    final path =
        '/route/v1/driving/$fromLon,$fromLat;$toLon,$toLat';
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

  /// Carte statique OSM (départ + arrivée).
  static String staticMapUrl({
    required double homeLat,
    required double homeLon,
    required double destLat,
    required double destLon,
    int width = 800,
    int height = 360,
  }) {
    final midLat = (homeLat + destLat) / 2;
    final midLon = (homeLon + destLon) / 2;
    final markers =
        '$homeLat,$homeLon,lightblue1|$destLat,$destLon,red-pushpin';
    return Uri.https('staticmap.openstreetmap.de', '/staticmap.php', {
      'center': '$midLat,$midLon',
      'zoom': '11',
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

  String get mapUrl => TravelService.staticMapUrl(
        homeLat: homeLat,
        homeLon: homeLon,
        destLat: destination.lat,
        destLon: destination.lon,
      );

  String get durationLabel {
    final d = duration;
    if (d == null) return '—';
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
