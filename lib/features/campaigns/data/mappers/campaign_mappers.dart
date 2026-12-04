import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../domain/entities/campaign.dart';
import '../../domain/entities/campaign_category.dart';

extension CampaignRowMapper on CampaignRow {
  Campaign toEntity() => Campaign(
        id: id,
        title: title,
        description: description,
        coverImage: coverImage,
        categoryId: categoryId,
        organizerId: organizerId,
        startDate: startDate,
        endDate: endDate,
        status: CampaignStatus.fromDb(status),
        locationName: locationName,
        address: address,
        latitude: latitude,
        longitude: longitude,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );
}

extension CampaignEntityMapper on Campaign {
  /// Companion complet (insertion ou upsert).
  CampaignsCompanion toCompanion() => CampaignsCompanion(
        id: Value(id),
        title: Value(title.trim()),
        description: Value(description.trim()),
        coverImage: Value(_blankToNull(coverImage)),
        categoryId: Value(categoryId),
        organizerId: Value(organizerId),
        startDate: Value(startDate),
        endDate: Value(endDate),
        status: Value(status.dbValue),
        locationName: Value(_blankToNull(locationName)),
        address: Value(_blankToNull(address)),
        latitude: Value(latitude),
        longitude: Value(longitude),
        createdAt: Value(createdAt),
        updatedAt: Value(updatedAt),
      );
}

extension CategoryRowMapper on CategoryRow {
  CampaignCategory toEntity() => CampaignCategory(
        id: id,
        name: name,
        description: description,
        iconName: iconName,
        isActive: isActive,
        position: position,
      );
}

String? _blankToNull(String? v) =>
    (v == null || v.trim().isEmpty) ? null : v.trim();
