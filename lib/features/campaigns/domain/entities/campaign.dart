/// Statut d'une campagne (conception §7.6 + « suspendue » de la page 15).
enum CampaignStatus {
  draft('draft', 'Brouillon'),
  scheduled('scheduled', 'Programmée'),
  active('active', 'En cours'),
  suspended('suspended', 'Suspendue'),
  completed('completed', 'Terminée'),
  cancelled('cancelled', 'Annulée'),
  archived('archived', 'Archivée');

  const CampaignStatus(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static CampaignStatus fromDb(String value) => values.firstWhere(
        (s) => s.dbValue == value,
        orElse: () => CampaignStatus.draft,
      );

  /// Statuts visibles dans l'espace public (donateurs / bénévoles).
  /// Une campagne terminée reste consultable (§12.C).
  static const Set<CampaignStatus> publicStatuses = {
    CampaignStatus.scheduled,
    CampaignStatus.active,
    CampaignStatus.completed,
  };

  /// Seules les campagnes en cours acceptent de nouveaux engagements (§8 r.7).
  bool get acceptsCommitments => this == CampaignStatus.active;

  /// Réceptions / distributions autorisées : y compris après la clôture, pour
  /// terminer les opérations (§12.C). Interdites pour brouillon, annulée,
  /// archivée.
  bool get acceptsStockMovements =>
      this == CampaignStatus.scheduled ||
      this == CampaignStatus.active ||
      this == CampaignStatus.suspended ||
      this == CampaignStatus.completed;

  bool get isFinished =>
      this == CampaignStatus.completed ||
      this == CampaignStatus.cancelled ||
      this == CampaignStatus.archived;
}

/// Campagne solidaire (conception §7.6).
class Campaign {
  const Campaign({
    required this.id,
    required this.title,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.description = '',
    this.coverImage,
    this.categoryId,
    this.additionalCategoryIds = const [],
    this.organizerId,
    this.startDate,
    this.endDate,
    this.locationName,
    this.address,
    this.latitude,
    this.longitude,
  });

  final String id;
  final String title;
  final String description;

  /// Chemin local (image choisie dans la galerie) ou URL http(s).
  final String? coverImage;
  final String? categoryId;

  /// Catégories supplémentaires (la principale reste dans [categoryId]).
  final List<String> additionalCategoryIds;
  final String? organizerId;
  final DateTime? startDate;
  final DateTime? endDate;
  final CampaignStatus status;

  // Lieu principal (étape 3 du formulaire).
  final String? locationName;
  final String? address;
  final double? latitude;
  final double? longitude;

  final DateTime createdAt;
  final DateTime updatedAt;

  bool get hasCoordinates => latitude != null && longitude != null;

  /// Catégorie principale + catégories supplémentaires, sans doublon.
  List<String> get allCategoryIds => [
        ?categoryId,
        ...additionalCategoryIds.where((id) => id != categoryId),
      ];

  Campaign copyWith({
    String? id,
    String? title,
    String? description,
    String? Function()? coverImage,
    String? Function()? categoryId,
    List<String>? additionalCategoryIds,
    String? Function()? organizerId,
    DateTime? Function()? startDate,
    DateTime? Function()? endDate,
    CampaignStatus? status,
    String? Function()? locationName,
    String? Function()? address,
    double? Function()? latitude,
    double? Function()? longitude,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Campaign(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      coverImage: coverImage != null ? coverImage() : this.coverImage,
      categoryId: categoryId != null ? categoryId() : this.categoryId,
      additionalCategoryIds:
          additionalCategoryIds ?? this.additionalCategoryIds,
      organizerId: organizerId != null ? organizerId() : this.organizerId,
      startDate: startDate != null ? startDate() : this.startDate,
      endDate: endDate != null ? endDate() : this.endDate,
      status: status ?? this.status,
      locationName: locationName != null ? locationName() : this.locationName,
      address: address != null ? address() : this.address,
      latitude: latitude != null ? latitude() : this.latitude,
      longitude: longitude != null ? longitude() : this.longitude,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Sérialisation (export, future synchronisation Firebase).
  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'description': description,
        'cover_image': coverImage,
        'category_id': categoryId,
        'additional_category_ids': additionalCategoryIds,
        'organizer_id': organizerId,
        'start_date': startDate?.toIso8601String(),
        'end_date': endDate?.toIso8601String(),
        'status': status.dbValue,
        'location_name': locationName,
        'address': address,
        'latitude': latitude,
        'longitude': longitude,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  factory Campaign.fromMap(Map<String, Object?> map) {
    DateTime? date(String key) {
      final v = map[key] as String?;
      return v == null ? null : DateTime.parse(v);
    }

    return Campaign(
      id: map['id']! as String,
      title: map['title']! as String,
      description: map['description'] as String? ?? '',
      coverImage: map['cover_image'] as String?,
      categoryId: map['category_id'] as String?,
      additionalCategoryIds: (map['additional_category_ids'] as List?)
              ?.whereType<String>()
              .toList() ??
          const [],
      organizerId: map['organizer_id'] as String?,
      startDate: date('start_date'),
      endDate: date('end_date'),
      status: CampaignStatus.fromDb(map['status'] as String? ?? 'draft'),
      locationName: map['location_name'] as String?,
      address: map['address'] as String?,
      latitude: (map['latitude'] as num?)?.toDouble(),
      longitude: (map['longitude'] as num?)?.toDouble(),
      createdAt: date('created_at')!,
      updatedAt: date('updated_at')!,
    );
  }
}
