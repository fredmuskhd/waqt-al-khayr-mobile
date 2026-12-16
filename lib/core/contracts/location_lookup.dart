class SharedLocation {
  const SharedLocation({
    required this.id,
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
  });

  final String id;
  final String name;
  final String address;
  final double latitude;
  final double longitude;
}

abstract interface class LocationLookup {
  Future<SharedLocation?> getLocation(String locationId);

  Stream<List<SharedLocation>> watchLocationsForCampaign(String campaignId);
}
