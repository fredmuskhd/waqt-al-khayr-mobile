import 'package:cloud_firestore/cloud_firestore.dart';

enum CommitmentType { donation, volunteer }

enum CommitmentStatus {
  pending,
  confirmed,
  waitlisted,
  completed,
  cancelled,
  rejected,
  noShow;

  String get firestoreValue =>
      this == CommitmentStatus.noShow ? 'no_show' : name;

  String get label => switch (this) {
    pending => 'En attente',
    confirmed => 'Confirmé',
    waitlisted => 'Liste d’attente',
    completed => 'Terminé',
    cancelled => 'Annulé',
    rejected => 'Refusé',
    noShow => 'Absent',
  };

  bool get isHistory => switch (this) {
    completed || cancelled || rejected || noShow => true,
    _ => false,
  };

  bool canTransitionTo(CommitmentStatus next) => switch (this) {
    pending => next == confirmed || next == cancelled || next == rejected,
    confirmed => next == completed || next == cancelled || next == noShow,
    waitlisted => next == cancelled || next == rejected,
    completed || cancelled || rejected || noShow => false,
  };

  static CommitmentStatus parse(Object? value) {
    return CommitmentStatus.values.firstWhere(
      (status) =>
          status.name == value ||
          status.firestoreValue == value ||
          (status == CommitmentStatus.noShow && value == 'noShow'),
      orElse: () =>
          throw FormatException('Statut d’engagement invalide: $value'),
    );
  }

  static CommitmentStatus forVolunteerReservation({
    required int capacity,
    required int reservedCount,
  }) {
    if (capacity < 1 || reservedCount < 0 || reservedCount > capacity) {
      throw ArgumentError('La capacité ou le nombre de places est invalide.');
    }
    return reservedCount < capacity
        ? CommitmentStatus.confirmed
        : CommitmentStatus.waitlisted;
  }
}

class Commitment {
  const Commitment({
    required this.id,
    required this.userId,
    required this.userName,
    required this.type,
    required this.status,
    required this.campaignId,
    required this.campaignTitle,
    required this.createdAt,
    this.needId,
    this.needTitle,
    this.quantity,
    this.unit,
    this.slotId,
    this.slotTitle,
    this.slotStartsAt,
    this.slotEndsAt,
    this.locationName,
    this.requiredSkills = const [],
    this.receivedQuantity,
    this.updatedAt,
  });

  final String id;
  final String userId;
  final String userName;
  final CommitmentType type;
  final CommitmentStatus status;
  final String campaignId;
  final String campaignTitle;
  final DateTime createdAt;
  final String? needId;
  final String? needTitle;
  final double? quantity;
  final String? unit;
  final String? slotId;
  final String? slotTitle;
  final DateTime? slotStartsAt;
  final DateTime? slotEndsAt;
  final String? locationName;
  final List<String> requiredSkills;
  final double? receivedQuantity;
  final DateTime? updatedAt;

  factory Commitment.fromMap(String id, Map<String, dynamic> data) {
    final typeName = data['type'];
    final type = CommitmentType.values.where((item) => item.name == typeName);
    final createdAt = data['createdAt'];
    final quantity = data['quantity'];
    final skills = data['requiredSkills'];
    if (type.isEmpty ||
        data['userId'] is! String ||
        data['userName'] is! String ||
        data['campaignId'] is! String ||
        data['campaignTitle'] is! String ||
        createdAt is! DateTime &&
            createdAt is! Timestamp ||
        skills != null &&
            (skills is! List || skills.any((value) => value is! String))) {
      throw const FormatException(
        'Les données de l’engagement sont invalides.',
      );
    }

    return Commitment(
      id: id,
      userId: data['userId'] as String,
      userName: data['userName'] as String,
      type: type.single,
      status: CommitmentStatus.parse(data['status']),
      campaignId: data['campaignId'] as String,
      campaignTitle: data['campaignTitle'] as String,
      createdAt: _readDate(createdAt),
      needId: data['needId'] as String?,
      needTitle: data['needTitle'] as String?,
      quantity: quantity is num ? quantity.toDouble() : null,
      unit: data['unit'] as String?,
      slotId: data['slotId'] as String?,
      slotTitle: data['slotTitle'] as String?,
      slotStartsAt: data['slotStartsAt'] == null
          ? null
          : _readDate(data['slotStartsAt']),
      slotEndsAt: data['slotEndsAt'] == null
          ? null
          : _readDate(data['slotEndsAt']),
      locationName: data['locationName'] as String?,
      requiredSkills: skills == null ? const [] : List<String>.from(skills),
      receivedQuantity: (data['receivedQuantity'] as num?)?.toDouble(),
      updatedAt: data['updatedAt'] == null
          ? null
          : _readDate(data['updatedAt']),
    );
  }

  Map<String, Object?> toMap() => {
    'userId': userId,
    'userName': userName,
    'type': type.name,
    'status': status.firestoreValue,
    'campaignId': campaignId,
    'campaignTitle': campaignTitle,
    'createdAt': createdAt,
    if (needId != null) 'needId': needId,
    if (needTitle != null) 'needTitle': needTitle,
    if (quantity != null) 'quantity': quantity,
    if (unit != null) 'unit': unit,
    if (slotId != null) 'slotId': slotId,
    if (slotTitle != null) 'slotTitle': slotTitle,
    if (slotStartsAt != null) 'slotStartsAt': slotStartsAt,
    if (slotEndsAt != null) 'slotEndsAt': slotEndsAt,
    if (locationName != null) 'locationName': locationName,
    if (slotId != null) 'requiredSkills': requiredSkills,
    if (receivedQuantity != null) 'receivedQuantity': receivedQuantity,
    if (updatedAt != null) 'updatedAt': updatedAt,
  };

  static DateTime _readDate(Object value) {
    if (value is DateTime) return value;
    if (value is Timestamp) return value.toDate();
    throw const FormatException('Date d’engagement invalide.');
  }
}
