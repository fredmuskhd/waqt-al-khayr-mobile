import '../../locations/domain/location.dart';
import 'package:latlong2/latlong.dart';
import '../../campaigns/domain/entities/campaign.dart';

class MapPoint {
  const MapPoint({
    required this.id,
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.type,
    required this.description,
    required this.phoneNumber,
    required this.openingHours,
  });

  final String id;
  final String name;
  final String address;
  final double latitude;
  final double longitude;
  final LocationType type;
  final String description;
  final String phoneNumber;
  final Map<String, String> openingHours;

  double distanceKilometersFrom(double latitude, double longitude) {
    return const Distance().as(
      LengthUnit.Kilometer,
      LatLng(latitude, longitude),
      LatLng(this.latitude, this.longitude),
    );
  }

  factory MapPoint.fromLocation(Location location) => MapPoint(
    id: location.id,
    name: location.name,
    address: location.address,
    latitude: location.latitude,
    longitude: location.longitude,
    type: location.type,
    description: location.description,
    phoneNumber: location.phoneNumber,
    openingHours: location.openingHours,
  );

  factory MapPoint.fromCampaign(Campaign campaign) => MapPoint(
    id: 'campaign-${campaign.id}',
    name: campaign.locationName?.trim().isNotEmpty == true
        ? campaign.locationName!.trim()
        : campaign.title,
    address: campaign.address ?? '',
    latitude: campaign.latitude!,
    longitude: campaign.longitude!,
    type: LocationType.collection,
    description: campaign.description,
    phoneNumber: '',
    openingHours: const {},
  );
}
