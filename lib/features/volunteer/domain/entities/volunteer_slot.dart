/// État d'un créneau de mission.
enum SlotStatus {
  active('active'),
  cancelled('cancelled');

  final String value;
  const SlotStatus(this.value);

  static SlotStatus fromValue(String value) =>
      SlotStatus.values.firstWhere((e) => e.value == value);
}

/// Un créneau de mission bénévole.
/// Stocké dans la collection Firestore `volunteer_slots`.
class VolunteerSlot {
  final String id;
  final String campaignId;
  final String locationId;
  final String title;
  final String? description;
  final DateTime startTime;
  final DateTime endTime;
  final int capacity; // nombre max de bénévoles
  final List<String> requiredSkills;
  final SlotStatus status;

  const VolunteerSlot({
    required this.id,
    required this.campaignId,
    required this.locationId,
    required this.title,
    this.description,
    required this.startTime,
    required this.endTime,
    required this.capacity,
    this.requiredSkills = const [],
    this.status = SlotStatus.active,
  });

  /// Durée estimée de la mission, en heures.
  double get durationInHours =>
      endTime.difference(startTime).inMinutes / 60;

  /// Places restantes, à partir du nombre de réservations actives.
  /// Les réservations annulées ne comptent pas.
  int availablePlaces(int activeBookings) {
    final left = capacity - activeBookings;
    return left < 0 ? 0 : left;
  }

  bool isFull(int activeBookings) => availablePlaces(activeBookings) == 0;

  factory VolunteerSlot.fromMap(String id, Map<String, dynamic> map) {
    return VolunteerSlot(
      id: id,
      campaignId: map['campaign_id'] as String,
      locationId: map['location_id'] as String,
      title: map['title'] as String,
      description: map['description'] as String?,
      startTime: _toDate(map['start_time']),
      endTime: _toDate(map['end_time']),
      capacity: (map['capacity'] as num).toInt(),
      requiredSkills: List<String>.from(map['required_skills'] ?? []),
      status: SlotStatus.fromValue(map['status'] as String? ?? 'active'),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'campaign_id': campaignId,
      'location_id': locationId,
      'title': title,
      'description': description,
      'start_time': startTime,
      'end_time': endTime,
      'capacity': capacity,
      'required_skills': requiredSkills,
      'status': status.value,
    };
  }
}

/// Accepte un DateTime, un texte ISO ou un Timestamp Firestore.
DateTime _toDate(dynamic value) {
  if (value == null) return DateTime.now();
  if (value is DateTime) return value;
  if (value is String) return DateTime.parse(value);
  return value.toDate() as DateTime; // Timestamp Firestore
}