import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import 'geo_point.dart';

export 'geo_point.dart';

/// Position actuelle de l'utilisateur (GPS via geolocator).
///
/// Renvoie `null` si le service de localisation est désactivé, si la
/// permission est refusée ou si la position est introuvable : l'interface
/// désactive alors le tri par proximité et le bouton « Utiliser ma position ».
final userPositionProvider = FutureProvider<GeoPoint?>((ref) async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) return null;

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return null;
    }

    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 15),
      ),
    );
    return GeoPoint(position.latitude, position.longitude);
  } catch (_) {
    return null;
  }
});