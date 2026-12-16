import 'package:cloud_firestore/cloud_firestore.dart';

class VolunteerSlot {
  const VolunteerSlot({
    required this.id,
    required this.campaignId,
    required this.campaignTitle,
    required this.title,
    required this.startsAt,
    required this.endsAt,
    required this.capacity,
    required this.reservedCount,
    required this.isOpen,
    this.requiredSkills = const [],
    this.locationName,
    this.description,
  });

  final String id;
  final String campaignId;
  final String campaignTitle;
  final String title;
  final DateTime startsAt;
  final DateTime endsAt;
  final int capacity;
  final int reservedCount;
  final bool isOpen;
  final List<String> requiredSkills;
  final String? locationName;
  final String? description;

  int get availablePlaces => (capacity - reservedCount).clamp(0, capacity);

  factory VolunteerSlot.fromMap(String id, Map<String, dynamic> data) {
    final startsAt = _date(data['startsAt']);
    final endsAt = _date(data['endsAt']);
    final capacity = data['capacity'];
    final reservedCount = data['reservedCount'] ?? 0;
    final skills = data['requiredSkills'];
    if (data['campaignId'] is! String ||
        data['campaignTitle'] is! String ||
        data['title'] is! String ||
        startsAt == null ||
        endsAt == null ||
        capacity is! int ||
        reservedCount is! int ||
        data['isOpen'] is! bool ||
        capacity < 1 ||
        reservedCount < 0 ||
        reservedCount > capacity ||
        skills != null &&
            (skills is! List || skills.any((value) => value is! String)) ||
        !endsAt.isAfter(startsAt)) {
      throw const FormatException('Les données du créneau sont invalides.');
    }

    return VolunteerSlot(
      id: id,
      campaignId: data['campaignId'] as String,
      campaignTitle: data['campaignTitle'] as String,
      title: data['title'] as String,
      startsAt: startsAt,
      endsAt: endsAt,
      capacity: capacity,
      reservedCount: reservedCount,
      isOpen: data['isOpen'] as bool,
      requiredSkills: skills == null ? const [] : List<String>.from(skills),
      locationName: data['locationName'] as String?,
      description: data['description'] as String?,
    );
  }

  Map<String, Object?> toMap() => {
    'campaignId': campaignId,
    'campaignTitle': campaignTitle,
    'title': title,
    'startsAt': startsAt,
    'endsAt': endsAt,
    'capacity': capacity,
    'reservedCount': reservedCount,
    'isOpen': isOpen,
    'requiredSkills': requiredSkills,
    'waitlistCommitmentIds': <String>[],
    if (locationName != null) 'locationName': locationName,
    if (description != null) 'description': description,
  };

  static DateTime? _date(Object? value) {
    if (value is DateTime) return value;
    if (value is Timestamp) return value.toDate();
    return null;
  }
}
