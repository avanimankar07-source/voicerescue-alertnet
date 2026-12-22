import 'dart:convert';
import 'package:http/http.dart' as http;

import 'place_matcher.dart';

/// Optional online geocoder fallback using free OpenStreetMap Nominatim.
///
/// Only called when:
/// 1. The app is NOT in "No-signal test ON" mode.
/// 2. The offline [PlaceMatcher] did not recognise the named place.
///
/// Always fails gracefully (returns null) if offline, rate-limited, or invalid.
class GeocoderService {
  final http.Client _client;

  GeocoderService({http.Client? client}) : _client = client ?? http.Client();

  Future<KnownPlace?> lookupOnline(
    String? locationText, {
    String countryCode = 'in',
  }) async {
    if (locationText == null) return null;
    final query = locationText.trim();
    if (query.isEmpty || query.toLowerCase() == 'unknown') return null;

    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
        'q': query,
        'format': 'jsonv2',
        'limit': '1',
        'countrycodes': countryCode,
      });

      final response = await _client.get(
        uri,
        headers: const {
          'Accept': 'application/json',
          'User-Agent': 'VoiceRescueAlertNetPrototype/1.0',
        },
      ).timeout(const Duration(seconds: 6));

      if (response.statusCode != 200) return null;
      final decoded = jsonDecode(response.body);
      if (decoded is! List || decoded.isEmpty) return null;

      final first = decoded.first;
      if (first is! Map) return null;

      final lat = double.tryParse(first['lat']?.toString() ?? '');
      final lng = double.tryParse(first['lon']?.toString() ?? '');
      if (lat == null || lng == null) return null;

      final display = first['display_name']?.toString().trim();
      final shortName = (display != null && display.isNotEmpty)
          ? display.split(',').first.trim()
          : query;

      return KnownPlace(
        name: shortName,
        aliases: [query.toLowerCase()],
        lat: lat,
        lng: lng,
      );
    } catch (_) {
      return null;
    }
  }
}
