import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/database_provider.dart';
import '../../../../core/location/user_position_provider.dart';
import '../../../../core/session/current_user_provider.dart';
import '../../data/repositories/drift_campaign_repository.dart';
import '../../domain/entities/campaign.dart';
import '../../domain/entities/campaign_category.dart';
import '../../domain/entities/campaign_overview.dart';
import '../../domain/repositories/campaign_repository.dart';
import '../../domain/services/campaign_query.dart';

// -----------------------------------------------------------------------------
// Repositories
// -----------------------------------------------------------------------------

final campaignRepositoryProvider = Provider<CampaignRepository>(
  (ref) => DriftCampaignRepository(ref.watch(appDatabaseProvider)),
);

final favoriteRepositoryProvider = Provider<FavoriteRepository>(
  (ref) => DriftFavoriteRepository(ref.watch(appDatabaseProvider)),
);

// -----------------------------------------------------------------------------
// Données de référence
// -----------------------------------------------------------------------------

final categoriesProvider = StreamProvider<List<CampaignCategory>>(
  (ref) => ref.watch(campaignRepositoryProvider).watchCategories(),
);

/// Met à jour les statuts dépendant des dates (programmée → en cours →
/// terminée) à l'ouverture des listes.
final automaticStatusRefreshProvider = FutureProvider<int>(
  (ref) => ref
      .watch(campaignRepositoryProvider)
      .refreshAutomaticStatuses(DateTime.now()),
);

// -----------------------------------------------------------------------------
// Filtres
// -----------------------------------------------------------------------------

class CampaignFilterNotifier extends Notifier<CampaignFilter> {
  @override
  CampaignFilter build() => const CampaignFilter();

  void setQuery(String query) => state = state.copyWith(query: query);

  void setCategory(String? categoryId) =>
      state = state.copyWith(categoryId: () => categoryId);

  void setPublicStatus(PublicStatusFilter status) =>
      state = state.copyWith(publicStatus: status);

  void setAdminStatus(CampaignStatus? status) =>
      state = state.copyWith(adminStatus: () => status);

  void setSort(CampaignSort sort) => state = state.copyWith(sort: sort);

  void reset() => state = CampaignFilter(sort: state.sort);
}

final publicCampaignFilterProvider =
    NotifierProvider<CampaignFilterNotifier, CampaignFilter>(
  CampaignFilterNotifier.new,
);

final adminCampaignFilterProvider =
    NotifierProvider<CampaignFilterNotifier, CampaignFilter>(
  CampaignFilterNotifier.new,
);

// -----------------------------------------------------------------------------
// Listes
// -----------------------------------------------------------------------------

/// Toutes les campagnes visibles publiquement (programmées, en cours,
/// terminées), réactives.
final publicCampaignsProvider = StreamProvider<List<CampaignOverview>>((ref) {
  ref.watch(automaticStatusRefreshProvider);
  return ref
      .watch(campaignRepositoryProvider)
      .watchCampaigns(statuses: CampaignStatus.publicStatuses);
});

/// Toutes les campagnes, tous statuts confondus (espace admin).
final adminCampaignsProvider = StreamProvider<List<CampaignOverview>>((ref) {
  ref.watch(automaticStatusRefreshProvider);
  return ref.watch(campaignRepositoryProvider).watchCampaigns();
});

/// Liste publique après recherche, filtres et tri.
final filteredPublicCampaignsProvider =
    Provider<AsyncValue<List<CampaignOverview>>>((ref) {
  final filter = ref.watch(publicCampaignFilterProvider);
  final position = ref.watch(userPositionProvider).value;
  return ref.watch(publicCampaignsProvider).whenData(
        (list) => CampaignQuery.apply(
          list,
          filter,
          now: DateTime.now(),
          userPosition: position,
        ),
      );
});

/// Liste administrative après recherche, filtres et tri.
final filteredAdminCampaignsProvider =
    Provider<AsyncValue<List<CampaignOverview>>>((ref) {
  final filter = ref.watch(adminCampaignFilterProvider);
  final position = ref.watch(userPositionProvider).value;
  return ref.watch(adminCampaignsProvider).whenData(
        (list) => CampaignQuery.apply(
          list,
          filter,
          now: DateTime.now(),
          userPosition: position,
        ),
      );
});

/// Nombre de campagnes par statut (compteurs des filtres admin).
final adminStatusCountsProvider = Provider<Map<CampaignStatus, int>>((ref) {
  final list = ref.watch(adminCampaignsProvider).value ?? const [];
  final counts = <CampaignStatus, int>{};
  for (final o in list) {
    counts.update(o.campaign.status, (v) => v + 1, ifAbsent: () => 1);
  }
  return counts;
});

// -----------------------------------------------------------------------------
// Détails
// -----------------------------------------------------------------------------

final campaignDetailsProvider =
    StreamProvider.family<CampaignOverview?, String>(
  (ref, id) => ref.watch(campaignRepositoryProvider).watchCampaign(id),
);

// -----------------------------------------------------------------------------
// Favoris — consommés par l'interface « Mes favoris » de la personne 4
// -----------------------------------------------------------------------------

final favoriteCampaignIdsProvider = StreamProvider<Set<String>>((ref) {
  final user = ref.watch(currentUserProvider);
  return ref.watch(favoriteRepositoryProvider).watchFavoriteIds(user.id);
});

/// Campagnes favorites de l'utilisateur connecté (y compris terminées).
final favoriteCampaignsProvider =
    Provider<AsyncValue<List<CampaignOverview>>>((ref) {
  final ids = ref.watch(favoriteCampaignIdsProvider);
  final campaigns = ref.watch(adminCampaignsProvider);
  return ids.when(
    data: (favIds) => campaigns.whenData(
      (list) => list
          .where(
            (o) =>
                favIds.contains(o.campaign.id) &&
                o.campaign.status != CampaignStatus.draft,
          )
          .toList(),
    ),
    loading: () => const AsyncValue.loading(),
    error: (e, st) => AsyncValue.error(e, st),
  );
});
