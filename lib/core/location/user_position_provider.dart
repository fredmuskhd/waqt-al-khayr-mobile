import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'geo_point.dart';

export 'geo_point.dart';

/// Position actuelle de l'utilisateur.
///
/// Point de branchement avec le module Carte / géolocalisation qui dispose déjà
/// des coordonnées : surchargez ce provider avec son service de localisation.
/// Tant qu'il renvoie `null`, le tri par proximité est indisponible et l'UI
/// l'indique.
final userPositionProvider = FutureProvider<GeoPoint?>((ref) async => null);
