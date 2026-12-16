import 'dart:math' as math;

/// Besoin quantifié d'une campagne (conception §7.7).
///
/// Exemple : Pain — objectif 50 unités, 35 reçus, 20 distribués.
class Need {
  const Need({
    required this.id,
    required this.campaignId,
    required this.name,
    required this.targetQuantity,
    required this.unit,
    required this.createdAt,
    required this.updatedAt,
    this.description,
    this.receivedQuantity = 0,
    this.distributedQuantity = 0,
    this.isUrgent = false,
    this.isActive = true,
  });

  final String id;
  final String campaignId;
  final String name;
  final String? description;
  final double targetQuantity;
  final String unit;

  /// Quantité physiquement reçue (somme des réceptions ± corrections).
  final double receivedQuantity;

  /// Quantité déjà distribuée aux bénéficiaires.
  final double distributedQuantity;

  final bool isUrgent;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Stock disponible pour une distribution.
  double get availableStock =>
      math.max(0.0, receivedQuantity - distributedQuantity);

  /// Quantité encore à collecter (ex. 50 - 35 = 15 pains).
  double get remainingQuantity =>
      math.max(0.0, targetQuantity - receivedQuantity);

  /// Progression de la collecte PHYSIQUE (reçus / objectif), bornée à 1.
  /// On n'utilise jamais les quantités promises ici (conception §12.A).
  double get progress => targetQuantity <= 0
      ? 0
      : (receivedQuantity / targetQuantity).clamp(0, 1).toDouble();

  /// Part du reçu déjà distribuée.
  double get distributionProgress => receivedQuantity <= 0
      ? 0
      : (distributedQuantity / receivedQuantity).clamp(0, 1).toDouble();

  bool get isReached => targetQuantity > 0 && receivedQuantity >= targetQuantity;

  Need copyWith({
    String? id,
    String? campaignId,
    String? name,
    String? Function()? description,
    double? targetQuantity,
    String? unit,
    double? receivedQuantity,
    double? distributedQuantity,
    bool? isUrgent,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Need(
      id: id ?? this.id,
      campaignId: campaignId ?? this.campaignId,
      name: name ?? this.name,
      description: description != null ? description() : this.description,
      targetQuantity: targetQuantity ?? this.targetQuantity,
      unit: unit ?? this.unit,
      receivedQuantity: receivedQuantity ?? this.receivedQuantity,
      distributedQuantity: distributedQuantity ?? this.distributedQuantity,
      isUrgent: isUrgent ?? this.isUrgent,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
