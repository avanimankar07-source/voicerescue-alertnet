import 'dart:math' as math;

/// Calculates great-circle distance between two GPS points in kilometres
/// using the Haversine formula.
///
/// Used by AlertNet (5 km radius filter) and by the GPS vs named-place
/// disagreement check.
double haversineDistanceKm({
  required double lat1,
  required double lng1,
  required double lat2,
  required double lng2,
}) {
  const earthRadiusKm = 6371.0;

  final dLat = _degToRad(lat2 - lat1);
  final dLng = _degToRad(lng2 - lng1);
  final rLat1 = _degToRad(lat1);
  final rLat2 = _degToRad(lat2);

  final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(rLat1) *
          math.cos(rLat2) *
          math.sin(dLng / 2) *
          math.sin(dLng / 2);

  final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  return earthRadiusKm * c;
}

double _degToRad(double degrees) => degrees * (math.pi / 180.0);
