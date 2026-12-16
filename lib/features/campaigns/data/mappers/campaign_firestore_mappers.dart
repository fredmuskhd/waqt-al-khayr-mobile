import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/utils/firestore_codec.dart';
import '../../domain/entities/campaign.dart';
import '../../domain/entities/campaign_category.dart';

/// Document Firestore -> entité [Campaign].
Campaign campaignFromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
  final d = doc.data() ?? const <String, dynamic>{};
  final epoch = DateTime.fromMillisecondsSinceEpoch(0);
  return Campaign(
    id: doc.id,
    title: d['title'] as String? ?? '',
    description: d['description'] as String? ?? '',
    coverImage: d['coverImage'] as String?,
    categoryId: d['categoryId'] as String?,
    customCategoryName: d['customCategoryName'] as String?,
    additionalCategoryIds:
        ((d['additionalCategoryIds'] as List?) ?? const <dynamic>[])
            .whereType<String>()
            .toList(),
    organizerId: d['organizerId'] as String?,
    startDate: readDate(d['startDate']),
    endDate: readDate(d['endDate']),
    status: CampaignStatus.fromDb(d['status'] as String? ?? 'draft'),
    locationName: d['locationName'] as String?,
    address: d['address'] as String?,
    latitude: readDoubleOrNull(d['latitude']),
    longitude: readDoubleOrNull(d['longitude']),
    createdAt: readDate(d['createdAt']) ?? epoch,
    updatedAt: readDate(d['updatedAt']) ?? epoch,
  );
}

/// Entité [Campaign] -> champs du document (l'id est l'id du document).
Map<String, dynamic> campaignToMap(Campaign c) => {
      'title': c.title,
      'description': c.description,
      'coverImage': c.coverImage,
      'categoryId': c.categoryId,
      'customCategoryName': c.customCategoryName,
      'additionalCategoryIds': c.additionalCategoryIds,
      'organizerId': c.organizerId,
      'startDate': toTimestamp(c.startDate),
      'endDate': toTimestamp(c.endDate),
      'status': c.status.dbValue,
      'locationName': c.locationName,
      'address': c.address,
      'latitude': c.latitude,
      'longitude': c.longitude,
      'createdAt': Timestamp.fromDate(c.createdAt),
      'updatedAt': Timestamp.fromDate(c.updatedAt),
    };

/// Document Firestore -> entité [CampaignCategory].
CampaignCategory categoryFromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
  final d = doc.data() ?? const <String, dynamic>{};
  return CampaignCategory(
    id: doc.id,
    name: d['name'] as String? ?? '',
    description: d['description'] as String?,
    iconName: d['iconName'] as String?,
    position: (d['position'] as num?)?.toInt() ?? 0,
    isActive: d['isActive'] as bool? ?? true,
  );
}
