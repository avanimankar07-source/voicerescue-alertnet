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
    // Pune landmarks
    KnownPlace(
      name: 'Shivajinagar Bridge',
      aliases: ['shivajinagar', 'shivaji nagar', 'शिवाजीनगर', 'bridge', 'pul', 'पुल'],
      lat: 18.5308,
      lng: 73.8475,
    ),
    KnownPlace(
      name: 'Deccan Gymkhana',
      aliases: ['deccan', 'gymkhana', 'डेक्कन'],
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
      aliases: ['kothrud', 'bus depot', 'कोथरूड'],
      lat: 18.5074,
      lng: 73.8077,
    ),
    KnownPlace(
      name: 'Swargate Bus Stand',
      aliases: ['swargate', 'bus stand', 'स्वारगेट'],
      lat: 18.5018,
      lng: 73.8636,
    ),
    KnownPlace(
      name: 'Hinjewadi Phase 1',
      aliases: ['hinjewadi', 'hinjawadi', 'हिंजवडी'],
      lat: 18.5913,
      lng: 73.7389,
    ),
    KnownPlace(
      name: 'Viman Nagar',
      aliases: ['viman nagar', 'airport', 'विमान नगर'],
      lat: 18.5679,
      lng: 73.9143,
    ),
    KnownPlace(
      name: 'Hadapsar',
      aliases: ['hadapsar', 'magarpatta', 'हडपसर'],
      lat: 18.5089,
      lng: 73.9259,
    ),
    KnownPlace(
      name: 'Katraj',
      aliases: ['katraj', 'कात्रज'],
      lat: 18.4575,
      lng: 73.8508,
    ),
    KnownPlace(
      name: 'Wakad',
      aliases: ['wakad', 'वाकड'],
      lat: 18.5987,
      lng: 73.7625,
    ),
    KnownPlace(
      name: 'Baner',
      aliases: ['baner', 'बाणेर'],
      lat: 18.5590,
      lng: 73.7868,
    ),
    KnownPlace(
      name: 'Aundh',
      aliases: ['aundh', 'औंध'],
      lat: 18.5580,
      lng: 73.8075,
    ),
    // Major Indian cities & regional landmarks
    KnownPlace(
      name: 'Mumbai Central',
      aliases: ['mumbai', 'bandra', 'dadar', 'मुंबई'],
      lat: 19.0760,
      lng: 72.8777,
    ),
    KnownPlace(
      name: 'Connaught Place, Delhi',
      aliases: ['delhi', 'new delhi', 'connaught place', 'दिल्ली'],
      lat: 28.6139,
      lng: 77.2090,
    ),
    KnownPlace(
      name: 'Nagpur Zero Mile',
      aliases: ['nagpur', 'sitabuldi', 'zero mile', 'नागपुर'],
      lat: 21.1458,
      lng: 79.0882,
    ),
    KnownPlace(
      name: 'Howrah Bridge, Kolkata',
      aliases: ['howrah bridge', 'howrah', 'kolkata', 'calcutta', 'कोलकाता'],
      lat: 22.5851,
      lng: 88.3468,
    ),
    KnownPlace(
      name: 'Chennai Central',
      aliases: ['chennai central', 'chennai', 'madras', 'marina beach', 'चेन्नई'],
      lat: 13.0827,
      lng: 80.2707,
    ),
    KnownPlace(
      name: 'Majestic, Bengaluru',
      aliases: ['bengaluru', 'bangalore', 'majestic', 'बेंगलुरु'],
      lat: 12.9716,
      lng: 77.5946,
    ),
    KnownPlace(
      name: 'Charminar, Hyderabad',
      aliases: ['hyderabad', 'charminar', 'secunderabad', 'हैदराबाद'],
      lat: 17.3616,
      lng: 78.4747,
    ),
    KnownPlace(
      name: 'Ahmedabad',
      aliases: ['ahmedabad', 'sabarmati', 'अहमदाबाद'],
      lat: 23.0225,
      lng: 72.5714,
    ),
    KnownPlace(
      name: 'Jaipur',
      aliases: ['jaipur', 'hawa mahal', 'जयपुर'],
      lat: 26.9124,
      lng: 75.7873,
    ),
    KnownPlace(
      name: 'Lucknow',
      aliases: ['lucknow', 'charbagh', 'लखनऊ'],
      lat: 26.8467,
      lng: 80.9462,
    ),
    KnownPlace(
      name: 'Patna',
      aliases: ['patna', 'gandhi maidan', 'पटना'],
      lat: 25.5941,
      lng: 85.1376,
    ),
    KnownPlace(
      name: 'Bhopal',
      aliases: ['bhopal', 'भोपाल'],
      lat: 23.2599,
      lng: 77.4126,
    ),
    KnownPlace(
      name: 'Guwahati',
      aliases: ['guwahati', 'assam', 'गुवाहाटी'],
      lat: 26.1445,
      lng: 91.7362,
    ),
    KnownPlace(
      name: 'Kochi',
      aliases: ['kochi', 'cochin', 'ernakulam', 'कोच्चि'],
      lat: 9.9312,
      lng: 76.2673,
    ),
    KnownPlace(
      name: 'Dehradun',
      aliases: ['dehradun', 'देहरादून'],
      lat: 30.3165,
      lng: 78.0322,
    ),
    KnownPlace(
      name: 'Surat',
      aliases: ['surat', 'सूरत'],
      lat: 21.1702,
      lng: 72.8311,
    ),
  ];

  static KnownPlace? matchPlace(String? locationText) {
    if (locationText == null) return null;
    final lower = locationText.trim().toLowerCase();
    if (lower.isEmpty || lower == 'unknown') return null;

    // Pick the longest matching alias so specific names (e.g. "Howrah Bridge")
    // beat generic words (e.g. "bridge").
    KnownPlace? bestPlace;
    var bestLength = 0;

    for (final place in places) {
      for (final alias in place.aliases) {
        if (lower.contains(alias) && alias.length > bestLength) {
          bestPlace = place;
          bestLength = alias.length;
        }
      }
    }
    return bestPlace;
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
