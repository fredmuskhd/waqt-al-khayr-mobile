/// Type de mouvement de stock (conception §7.8).
enum TransactionType {
  received('received', 'Réception', 1),
  distributed('distributed', 'Distribution', -1),
  adjustmentIn('adjustment_in', 'Correction (+)', 1),
  adjustmentOut('adjustment_out', 'Correction (−)', -1);

  const TransactionType(this.dbValue, this.label, this.sign);

  final String dbValue;
  final String label;

  /// +1 : augmente la quantité concernée, -1 : la diminue.
  final int sign;

  bool get isCorrection => this == adjustmentIn || this == adjustmentOut;

  static TransactionType fromDb(String value) => values.firstWhere(
        (t) => t.dbValue == value,
        orElse: () => throw ArgumentError('Type de mouvement inconnu : $value'),
      );
}

/// Mouvement de stock enregistré par un administrateur.
class NeedTransaction {
  const NeedTransaction({
    required this.id,
    required this.needId,
    required this.userId,
    required this.type,
    required this.quantity,
    required this.receivedAfter,
    required this.distributedAfter,
    required this.createdAt,
    this.note,
    this.needName,
    this.unit,
    this.userName,
  });

  final String id;
  final String needId;

  /// Administrateur auteur du mouvement.
  final String userId;
  final TransactionType type;

  /// Toujours strictement positive ; le sens est donné par [type].
  final double quantity;
  final String? note;

  /// État du stock juste après le mouvement (traçabilité).
  final double receivedAfter;
  final double distributedAfter;
  final DateTime createdAt;

  // Champs de lecture (jointures), absents à l'écriture.
  final String? needName;
  final String? unit;
  final String? userName;

  /// Quantité reçue AVANT le mouvement (ancienne valeur d'une correction).
  double get receivedBefore => switch (type) {
        TransactionType.received ||
        TransactionType.adjustmentIn =>
          receivedAfter - quantity,
        TransactionType.adjustmentOut => receivedAfter + quantity,
        TransactionType.distributed => receivedAfter,
      };

  Map<String, Object?> toMap() => {
        'id': id,
        'need_id': needId,
        'user_id': userId,
        'transaction_type': type.dbValue,
        'quantity': quantity,
        'note': note,
        'received_after': receivedAfter,
        'distributed_after': distributedAfter,
        'created_at': createdAt.toIso8601String(),
      };
}
