import 'haversine.dart';

/// Tiny offline gazetteer used for the prototype so we can:
/// 1. Map a named place when GPS is unavailable.
/// 2. Warn the coordinator when GPS and the named place disagree.
///
/// In a production version, this would use an offline OpenStreetMap/Nominatim extract.
class KnownPlace {
  final String name;
  final List<String> aliases;
  final double lat;
  final double lng;

  const KnownPlace({
    required this.name,
    required this.aliases,
    required this.lat,
    required this.lng,
  });
}

class LocationResolution {
  final String locationSource; // 'gps' | 'named_place' | 'unknown'
  final KnownPlace? matchedPlace;
  final String? warning;

  const LocationResolution({
    required this.locationSource,
    this.matchedPlace,
    this.warning,
  });
}

class PlaceMatcher {
  /// Default reference city centre (Nagpur / Pune demo landmarks — India).
  static const double demoCenterLat = 18.5204;
  static const double demoCenterLng = 73.8567;

  /// Disagreement threshold in km between GPS fix and named place.
  static const double disagreementThresholdKm = 5.0;

  static const List<KnownPlace> places = [
    KnownPlace(
      name: 'Shivajinagar Bridge',
      aliases: ['shivajinagar', 'shivaji nagar', 'bridge', 'pul', 'पुल'],
      lat: 18.5308,
      lng: 73.8475,
    ),
    KnownPlace(
      name: 'Deccan Gymkhana',
      aliases: ['deccan', 'gymkhana'],
      lat: 18.5167,
      lng: 73.8415,
    ),
    KnownPlace(
      name: 'Pune Railway Station',
      aliases: ['pune station', 'railway station', 'station', 'स्टेशन'],
      lat: 18.5289,
      lng: 73.8744,
    ),
    KnownPlace(
      name: 'Kothrud Depot',
      aliases: ['kothrud', 'bus depot'],
      lat: 18.5074,
      lng: 73.8077,
    ),
    KnownPlace(
      name: 'Swargate Bus Stand',
      aliases: ['swargate', 'bus stand'],
      lat: 18.5018,
      lng: 73.8636,
    ),
    KnownPlace(
      name: 'Hinjewadi Phase 1',
      aliases: ['hinjewadi', 'hinjawadi'],
      lat: 18.5913,
      lng: 73.7389,
    ),
    KnownPlace(
      name: 'Viman Nagar',
      aliases: ['viman nagar', 'airport'],
      lat: 18.5679,
      lng: 73.9143,
    ),
    KnownPlace(
      name: 'Mumbai Central',
      aliases: ['mumbai', 'bandra', 'dadar'],
      lat: 19.0760,
      lng: 72.8777,
    ),
    KnownPlace(
      name: 'Connaught Place, Delhi',
      aliases: ['delhi', 'new delhi', 'connaught place'],
      lat: 28.6139,
      lng: 77.2090,
    ),
    KnownPlace(
      name: 'Nagpur Zero Mile',
      aliases: ['nagpur', 'sitabuldi', 'zero mile'],
      lat: 21.1458,
      lng: 79.0882,
    ),
  ];

  static KnownPlace? matchPlace(String? locationText) {
    if (locationText == null) return null;
    final lower = locationText.trim().toLowerCase();
    if (lower.isEmpty || lower == 'unknown') return null;

    for (final place in places) {
      for (final alias in place.aliases) {
        if (lower.contains(alias)) {
          return place;
        }
      }
    }
    return null;
  }

  /// Resolves GPS first, then falls back to the named place in the message.
  /// If BOTH exist and are more than [disagreementThresholdKm] apart,
  /// produces a warning for the coordinator.
  static LocationResolution resolve({
    required double? gpsLat,
    required double? gpsLng,
    required String? namedLocationText,
  }) {
    final matched = matchPlace(namedLocationText);
    final hasGps = gpsLat != null && gpsLng != null;

    if (hasGps && matched != null) {
      final distanceKm = haversineDistanceKm(
        lat1: gpsLat,
        lng1: gpsLng,
        lat2: matched.lat,
        lng2: matched.lng,
      );
      if (distanceKm > disagreementThresholdKm) {
        return LocationResolution(
          locationSource: 'gps',
          matchedPlace: matched,
          warning:
              'Location mismatch: GPS is ${distanceKm.toStringAsFixed(1)} km away from named place "${matched.name}". Verify location manually.',
        );
      }
      return LocationResolution(
        locationSource: 'gps',
        matchedPlace: matched,
      );
    }

    if (hasGps) {
      return const LocationResolution(locationSource: 'gps');
    }

    if (matched != null) {
      return LocationResolution(
        locationSource: 'named_place',
        matchedPlace: matched,
        warning:
            'No GPS fix. Using named place "${matched.name}" from the message — verify accuracy.',
      );
    }

    return const LocationResolution(
      locationSource: 'unknown',
      warning: 'No GPS fix and no recognised place name in message.',
    );
  }
}
