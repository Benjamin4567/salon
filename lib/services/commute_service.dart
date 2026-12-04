import 'dart:convert';

import 'package:http/http.dart' as http;

/// Trajet voiture via Nominatim (géocode) + OSRM (open source, sans clé).
class CommuteService {
  CommuteService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static const _userAgent = 'SalonBrief/1.0 (local dashboard)';

  Future<({double lat, double lon})?> geocode(String address) async {
    final q = address.trim();
    if (q.isEmpty) return null;
    final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
      'q': q,
      'format': 'json',
      'limit': '1',
    });
    final res = await _client
        .get(uri, headers: {'User-Agent': _userAgent})
        .timeout(const Duration(seconds: 12));
    if (res.statusCode < 200 || res.statusCode >= 300) return null;
    final list = jsonDecode(res.body);
    if (list is! List || list.isEmpty) return null;
    final first = list.first;
    if (first is! Map) return null;
    final lat = double.tryParse('${first['lat']}');
    final lon = double.tryParse('${first['lon']}');
    if (lat == null || lon == null) return null;
    return (lat: lat, lon: lon);
  }

  /// Durée de trajet en minutes (réseau OSM, pas de trafic live).
  Future<int?> driveMinutes({
    required String fromAddress,
    required String toAddress,
  }) async {
    final from = await geocode(fromAddress);
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    final to = await geocode(toAddress);
    if (from == null || to == null) return null;

    final path =
        '/route/v1/driving/${from.lon},${from.lat};${to.lon},${to.lat}';
    final uri = Uri.https('router.project-osrm.org', path, {
      'overview': 'false',
    });
    final res = await _client
        .get(uri, headers: {'User-Agent': _userAgent})
        .timeout(const Duration(seconds: 15));
    if (res.statusCode < 200 || res.statusCode >= 300) return null;
    final map = jsonDecode(res.body);
    if (map is! Map) return null;
    if (map['code'] != 'Ok') return null;
    final routes = map['routes'];
    if (routes is! List || routes.isEmpty) return null;
    final duration = (routes.first as Map)['duration'];
    if (duration is! num) return null;
    return (duration / 60).ceil().clamp(1, 24 * 60);
  }

  static String? leaveAtFrom({
    required String startAt,
    required int travelMinutes,
    required int marginMinutes,
    DateTime? now,
  }) {
    final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(startAt.trim());
    if (m == null) return null;
    final base = now ?? DateTime.now();
    final leave = DateTime(
      base.year,
      base.month,
      base.day,
      int.parse(m.group(1)!),
      int.parse(m.group(2)!),
    ).subtract(Duration(minutes: travelMinutes + marginMinutes));
    final hh = leave.hour.toString().padLeft(2, '0');
    final mm = leave.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }
}
