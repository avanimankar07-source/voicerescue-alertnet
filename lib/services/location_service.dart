import 'package:geolocator/geolocator.dart';

class GpsResult {
  final double? lat;
  final double? lng;
  final String statusMessage;
  final bool hasFix;

  const GpsResult({
    this.lat,
    this.lng,
    required this.statusMessage,
    required this.hasFix,
  });
}

/// Fetches device GPS coordinates safely, handling disabled GPS or denied permissions.
class LocationService {
  Future<GpsResult> getCurrentLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const GpsResult(
          hasFix: false,
          statusMessage: 'GPS is turned off. Will fall back to named place.',
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return const GpsResult(
            hasFix: false,
            statusMessage:
                'Location permission denied. Will fall back to named place.',
          );
        }
      }

      if (permission == LocationPermission.deniedForever) {
        return const GpsResult(
          hasFix: false,
          statusMessage:
              'Location permission permanently denied. Will fall back to named place.',
        );
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );

      return GpsResult(
        lat: pos.latitude,
        lng: pos.longitude,
        hasFix: true,
        statusMessage:
            'GPS fix: ${pos.latitude.toStringAsFixed(4)}, ${pos.longitude.toStringAsFixed(4)}',
      );
    } catch (e) {
      return GpsResult(
        hasFix: false,
        statusMessage: 'Could not get GPS fix ($e). Falling back to named place.',
      );
    }
  }
}
