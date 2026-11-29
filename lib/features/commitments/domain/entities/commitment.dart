/// Type d'engagement : un don (donateur) ou une mission (bénévole).
enum CommitmentType {
  donation('donation'),
  volunteer('volunteer');

  final String value;
  const CommitmentType(this.value);

  static CommitmentType fromValue(String value) =>
      CommitmentType.values.firstWhere((e) => e.value == value);
}

/// Cycle de vie d'un engagement.
enum CommitmentStatus {
  pending('pending'),
  confirmed('confirmed'),
  completed('completed'),
  cancelled('cancelled'),
  rejected('rejected'),
  noShow('no_show');

  final String value;
  const CommitmentStatus(this.value);

  static CommitmentStatus fromValue(String value) =>
      CommitmentStatus.values.firstWhere((e) => e.value == value);
}

/// Un engagement : promesse de don ou réservation de mission.
/// Stocké dans la collection Firestore `commitments`.
class Commitment {
  final String id;
  final String userId;
  final String campaignId;
  final String? needId; // rempli pour un don
  final String? slotId; // rempli pour une mission
  final CommitmentType type;
  final double? quantity; // rempli pour un don
  final CommitmentStatus status;
  final String? note;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Commitment({
    required this.id,
    required this.userId,
    required this.campaignId,
    this.needId,
    this.slotId,
    required this.type,
    this.quantity,
    required this.status,
    this.note,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isDonation => type == CommitmentType.donation;
  bool get isVolunteer => type == CommitmentType.volunteer;

  /// Un engagement actif compte dans la quantité promise
  /// ou dans les places occupées d'un créneau.
  bool get isActive =>
      status == CommitmentStatus.pending ||
          status == CommitmentStatus.confirmed;

  Commitment copyWith({
    CommitmentStatus? status,
    double? quantity,
    String? note,
    DateTime? updatedAt,
  }) {
    return Commitment(
      id: id,
      userId: userId,
      campaignId: campaignId,
      needId: needId,
      slotId: slotId,
      type: type,
      quantity: quantity ?? this.quantity,
      status: status ?? this.status,
      note: note ?? this.note,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }

  /// [id] est l'identifiant du document Firestore.
  factory Commitment.fromMap(String id, Map<String, dynamic> map) {
    return Commitment(
      id: id,
      userId: map['user_id'] as String,
      campaignId: map['campaign_id'] as String,
      needId: map['need_id'] as String?,
      slotId: map['slot_id'] as String?,
      type: CommitmentType.fromValue(map['commitment_type'] as String),
      quantity: (map['quantity'] as num?)?.toDouble(),
      status: CommitmentStatus.fromValue(map['status'] as String),
      note: map['note'] as String?,
      createdAt: _toDate(map['created_at']),
      updatedAt: _toDate(map['updated_at']),
    );
  }

  /// L'id n'est pas dans la map : c'est l'id du document.
  /// Firestore convertit automatiquement DateTime en Timestamp.
  Map<String, dynamic> toMap() {
    return {
      'user_id': userId,
      'campaign_id': campaignId,
      'need_id': needId,
      'slot_id': slotId,
      'commitment_type': type.value,
      'quantity': quantity,
      'status': status.value,
      'note': note,
      'created_at': createdAt,
      'updated_at': updatedAt,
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