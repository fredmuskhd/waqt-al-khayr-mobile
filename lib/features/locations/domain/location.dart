enum LocationType {
  collection('collection', 'Collecte'),
  distribution('distribution', 'Distribution'),
  association('association', 'Association');

  const LocationType(this.value, this.label);

  final String value;
  final String label;

  static LocationType fromValue(Object? value) {
    return LocationType.values.firstWhere(
      (type) => type.value == value,
      orElse: () => throw const FormatException(
        'Le type de lieu enregistré est inconnu.',
      ),
    );
  }
}

class Location {
  const Location({
    required this.id,
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.type,
    this.description = '',
    this.phoneNumber = '',
    this.openingHours = const {},
    this.isActive = true,
    this.campaignIds = const [],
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
  final bool isActive;
  final List<String> campaignIds;

  factory Location.fromMap(String id, Map<String, dynamic> data) {
    final latitude = data['latitude'];
    final longitude = data['longitude'];
    if (data['name'] is! String ||
        data['address'] is! String ||
        latitude is! num ||
        longitude is! num ||
        !latitude.isFinite ||
        !longitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      throw const FormatException('Les informations du lieu sont invalides.');
    }

    return Location(
      id: id,
      name: data['name'] as String,
      address: data['address'] as String,
      latitude: latitude.toDouble(),
      longitude: longitude.toDouble(),
      type: LocationType.fromValue(data['type']),
      description: data['description'] as String? ?? '',
      phoneNumber: data['phoneNumber'] as String? ?? '',
      openingHours: Map<String, String>.from(
        data['openingHours'] as Map? ?? const {},
      ),
      isActive: data['isActive'] as bool? ?? true,
      campaignIds: (data['campaignIds'] as List<Object?>? ?? const [])
          .whereType<String>()
          .toList(growable: false),
    );
  }

  Map<String, Object?> toMap() => {
    'name': name.trim(),
    'address': address.trim(),
    'latitude': latitude,
    'longitude': longitude,
    'type': type.value,
    'description': description.trim(),
    'phoneNumber': phoneNumber.trim(),
    'openingHours': openingHours,
    'isActive': isActive,
    'campaignIds': campaignIds,
  };
}
