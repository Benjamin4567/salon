import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models.dart';

class PartyService {
  /// Convertit le lien Zonko /liste/... en endpoint API public.
  static String? apiUrlFromListUrl(String raw) {
    final url = raw.trim();
    if (url.isEmpty) return null;
    final uri = Uri.tryParse(url);
    if (uri == null) return null;

    // Déjà une URL API
    if (uri.path.contains('/api/public/guest-list/')) {
      return uri.toString();
    }

    // https://events.zonko.ch/liste/<id>
    final parts = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (parts.length >= 2 && parts[0] == 'liste') {
      final id = parts[1];
      return '${uri.scheme}://${uri.host}/api/public/guest-list/$id';
    }
    return null;
  }

  Future<PartySnapshot> fetch(AppConfig config) async {
    final api = apiUrlFromListUrl(config.partyListUrl);
    if (api == null) {
      throw StateError('Lien fête Zonko manquant ou invalide');
    }
    final response = await http.get(Uri.parse(api)).timeout(
      const Duration(seconds: 12),
    );
    if (response.statusCode != 200) {
      throw StateError('Fête HTTP ${response.statusCode}');
    }
    final map = jsonDecode(response.body) as Map<String, dynamic>;
    return PartySnapshot.fromJson(map);
  }
}
