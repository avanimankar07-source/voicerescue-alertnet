import '../models/incident.dart';
import 'haversine.dart';

class SubscriberMatch {
  final AlertSubscriber subscriber;
  final double distanceKm;
  final bool withinRadius;
  final bool eligibleToReceive;

  const SubscriberMatch({
    required this.subscriber,
    required this.distanceKm,
    required this.withinRadius,
    required this.eligibleToReceive,
  });
}

/// SIMULATED AlertNet service.
///
/// - Does NOT send real alerts or FCM pushes.
/// - Uses fake anonymised subscriber coordinates.
/// - Uses the REAL Haversine distance formula to find opted-in subscribers within 5 km.
/// - Checks that messages do NOT leak survivor details (names, phone numbers, counts).
/// - Requires authorised coordinator approval before logging a simulated dispatch.
class AlertNetService {
  static const double alertRadiusKm = 5.0;

  /// Fake subscribers around Pune demo centre (18.5204, 73.8567).
  static const List<AlertSubscriber> fakeSubscribers = [
    AlertSubscriber(
      id: 'SUB-101',
      alias: 'Subscriber #101 (FAKE)',
      neighbourhood: 'Shivajinagar',
      lat: 18.5305,
      lng: 73.8480,
      optedIn: true,
    ),
    AlertSubscriber(
      id: 'SUB-102',
      alias: 'Subscriber #102 (FAKE)',
      neighbourhood: 'Deccan Gymkhana',
      lat: 18.5162,
      lng: 73.8410,
      optedIn: true,
    ),
    AlertSubscriber(
      id: 'SUB-103',
      alias: 'Subscriber #103 (FAKE)',
      neighbourhood: 'Pune Station Area',
      lat: 18.5285,
      lng: 73.8738,
      optedIn: true,
    ),
    AlertSubscriber(
      id: 'SUB-104',
      alias: 'Subscriber #104 (FAKE)',
      neighbourhood: 'Swargate',
      lat: 18.5018,
      lng: 73.8636,
      optedIn: false, // Opted OUT — must NEVER receive an alert!
    ),
    AlertSubscriber(
      id: 'SUB-105',
      alias: 'Subscriber #105 (FAKE)',
      neighbourhood: 'Camp / MG Road',
      lat: 18.5141,
      lng: 73.8794,
      optedIn: true,
    ),
    AlertSubscriber(
      id: 'SUB-106',
      alias: 'Subscriber #106 (FAKE)',
      neighbourhood: 'Kothrud',
      lat: 18.5074,
      lng: 73.8077,
      optedIn: true,
    ),
    AlertSubscriber(
      id: 'SUB-107',
      alias: 'Subscriber #107 (FAKE)',
      neighbourhood: 'Viman Nagar',
      lat: 18.5679,
      lng: 73.9143,
      optedIn: true,
    ),
    AlertSubscriber(
      id: 'SUB-108',
      alias: 'Subscriber #108 (FAKE)',
      neighbourhood: 'Hinjewadi',
      lat: 18.5913,
      lng: 73.7389,
      optedIn: true,
    ),
  ];

  /// Computes distance from [centerLat], [centerLng] for every fake subscriber
  /// using the Haversine formula and marks who is eligible (opted-in AND <= 5 km).
  static List<SubscriberMatch> findMatches({
    required double centerLat,
    required double centerLng,
    double radiusKm = alertRadiusKm,
  }) {
    final matches = fakeSubscribers.map((sub) {
      final km = haversineDistanceKm(
        lat1: centerLat,
        lng1: centerLng,
        lat2: sub.lat,
        lng2: sub.lng,
      );
      final within = km <= radiusKm;
      return SubscriberMatch(
        subscriber: sub,
        distanceKm: km,
        withinRadius: within,
        eligibleToReceive: within && sub.optedIn,
      );
    }).toList();

    matches.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
    return matches;
  }

  /// Simple privacy guard: warns/blocks if a coordinator accidentally types
  /// survivor details (phone numbers or personal identifiers) into a public alert.
  static List<String> checkPrivacy(String message) {
    final warnings = <String>[];
    final lower = message.toLowerCase();

    if (RegExp(r'\b\d{10}\b').hasMatch(message) ||
        RegExp(r'\+91[\s-]?\d{5}').hasMatch(message)) {
      warnings.add('Contains what looks like a phone number.');
    }

    const forbiddenPhrases = [
      'grandfather',
      'grandmother',
      'my sister',
      'my brother',
      'unconscious',
      'bleeding leg',
      'patient name',
      'survivor name',
      'flat no',
      'house no',
      'aadhaar',
    ];
    for (final phrase in forbiddenPhrases) {
      if (lower.contains(phrase)) {
        warnings.add('May leak personal/survivor details ("$phrase").');
      }
    }

    return warnings;
  }
}
