import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../campaigns/domain/entities/campaign.dart';
import '../../campaigns/presentation/providers/campaign_providers.dart';
import '../../locations/data/location_repository.dart';
import '../domain/map_point.dart';

class MapRepository {
  const MapRepository(this._locations);

  final LocationRepository _locations;

  Stream<List<MapPoint>> watchPoints({String? campaignId}) {
    return _locations.watchLocations(campaignId: campaignId).map(
      (locations) =>
          locations.map(MapPoint.fromLocation).toList(growable: false),
    );
  }
}

final mapRepositoryProvider = Provider<MapRepository>((ref) {
  return MapRepository(ref.watch(locationRepositoryProvider));
});

final mapPointsProvider = StreamProvider<List<MapPoint>>((ref) {
  return ref.watch(mapRepositoryProvider).watchPoints();
});

final mapPointsForCampaignProvider =
    StreamProvider.family<List<MapPoint>, String>((ref, campaignId) {
      return ref
          .watch(mapRepositoryProvider)
          .watchPoints(campaignId: campaignId);
    });

final campaignMapPointsProvider =
    StreamProvider.family<List<MapPoint>, String?>((ref, campaignId) {
      return ref
          .watch(campaignRepositoryProvider)
          .watchCampaigns(statuses: CampaignStatus.publicStatuses)
          .map(
            (campaigns) => campaigns
                .where((overview) {
                  final campaign = overview.campaign;
                  return campaign.hasCoordinates &&
                      (campaignId == null || campaign.id == campaignId);
                })
                .map((overview) => MapPoint.fromCampaign(overview.campaign))
                .toList(growable: false),
          );
    });
