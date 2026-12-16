import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/location/user_position_provider.dart';
import '../../../../core/session/current_user_provider.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../campaign_paths.dart';
import '../../domain/services/campaign_query.dart';
import '../providers/campaign_providers.dart';
import '../widgets/campaign_card.dart';
import '../widgets/campaign_filters.dart';

/// Page 05 — Découverte / liste des campagnes solidaires.
class CampaignsPage extends ConsumerWidget {
  const CampaignsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final campaigns = ref.watch(filteredPublicCampaignsProvider);
    final filter = ref.watch(publicCampaignFilterProvider);
    final position = ref.watch(userPositionProvider).value;
    final favorites = ref.watch(favoriteCampaignIdsProvider).value ?? const <String>{};

    return Scaffold(
      appBar: AppBar(
        title: const Text('Les campagnes solidaires'),
        actions: [
          CampaignSortButton(filterProvider: publicCampaignFilterProvider),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: CampaignSearchField(
              filterProvider: publicCampaignFilterProvider,
            ),
          ),
          CategoryFilterChips(filterProvider: publicCampaignFilterProvider),
          const PublicStatusChips(),
          if (filter.sort == CampaignSort.proximity && position == null)
            const _InfoStrip(
              text: 'Position indisponible : les campagnes sont triées par '
                  'date de fin.',
            ),
          const SizedBox(height: 4),
          Expanded(
            child: campaigns.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => ErrorState(error: e),
              data: (list) {
                if (list.isEmpty) {
                  return EmptyState(
                    icon: CupertinoIcons.search,
                    title: 'Aucune campagne trouvée',
                    message: filter.hasActiveFilters
                        ? 'Essayez d\'autres mots-clés ou retirez des filtres.'
                        : 'Les prochaines initiatives apparaîtront ici.',
                    action: filter.hasActiveFilters
                        ? OutlinedButton(
                            onPressed: ref
                                .read(publicCampaignFilterProvider.notifier)
                                .reset,
                            child: const Text('Réinitialiser les filtres'),
                          )
                        : null,
                  );
                }
                return RefreshIndicator(
                                    onRefresh: () => ref.refresh(publicCampaignsProvider.future),
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: list.length,
                    separatorBuilder: (_, i) => const SizedBox(height: 14),
                    itemBuilder: (context, i) {
                      final o = list[i];
                      return CampaignCard(
                        overview: o,
                        distanceKm: CampaignQuery.distanceKm(o, position),
                        isFavorite: favorites.contains(o.campaign.id),
                        onToggleFavorite: () =>
                            _toggleFavorite(context, ref, o.campaign.id),
                        onTap: () =>
                            context.push(CampaignPaths.details(o.campaign.id)),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleFavorite(
    BuildContext context,
    WidgetRef ref,
    String campaignId,
  ) async {
    try {
      final added = await ref
          .read(favoriteRepositoryProvider)
          .toggle(ref.read(currentUserProvider).id, campaignId);
      if (context.mounted) {
        showSnack(
          context,
          added ? 'Ajoutée à vos favoris' : 'Retirée de vos favoris',
        );
      }
    } on FirebaseException catch (error) {
      if (context.mounted) {
        showSnack(
          context,
          'Mise à jour des favoris impossible : ${error.message ?? error.code}',
          error: true,
        );
      }
    } catch (error) {
      if (context.mounted) {
        showSnack(
          context,
          'Mise à jour des favoris impossible : $error',
          error: true,
        );
      }
    }
  }
}

class _InfoStrip extends StatelessWidget {
  const _InfoStrip({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          const Icon(CupertinoIcons.info_circle, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}
