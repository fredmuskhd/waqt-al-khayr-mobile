import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/session/current_user_provider.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../campaign_paths.dart';
import '../../domain/entities/campaign.dart';
import '../campaign_share.dart';
import '../providers/campaign_providers.dart';
import '../widgets/campaign_details_view.dart';

/// Page 06 — Détails d'une campagne (espace public).
class CampaignDetailsPage extends ConsumerWidget {
  const CampaignDetailsPage({super.key, required this.campaignId});

  final String campaignId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final details = ref.watch(campaignDetailsProvider(campaignId));
    final isFavorite = ref.watch(
      favoriteCampaignIdsProvider
          .select((ids) => ids.value?.contains(campaignId) ?? false),
    );

    return details.when(
        loading: () => Scaffold(
          appBar: AppBar(),
          body: const Center(child: CircularProgressIndicator()),
        ),
        error: (e, _) => Scaffold(appBar: AppBar(), body: ErrorState(error: e)),
        data: (overview) {
          // Les brouillons ne sont jamais visibles publiquement.
          if (overview == null ||
              overview.campaign.status == CampaignStatus.draft) {
            return Scaffold(
              appBar: AppBar(),
              body: const EmptyState(
                icon: CupertinoIcons.eye_slash,
                title: 'Campagne introuvable',
                message: 'Elle a peut-être été supprimée ou n\'est pas encore '
                    'publiée.',
              ),
            );
          }

          // Premier besoin encore ouvert, pour le bouton « Contribuer ».
          final firstOpenNeed =
              overview.needs.where((n) => !n.isReached).firstOrNull;

          return Scaffold(
            body: CampaignDetailsView(
            overview: overview,
            isFavorite: isFavorite,
            onShare: () => CampaignShare.share(overview),
            onToggleFavorite: () => _toggleFavorite(context, ref),
            onNeedTap: (need) =>
                context.push(ExternalPaths.contribute(campaignId, need.id)),
            onContribute: firstOpenNeed == null
                ? null
                : () => context.push(
                      ExternalPaths.contribute(campaignId, firstOpenNeed.id),
                    ),
            onVolunteer: () => context.push(ExternalPaths.volunteer(campaignId)),
            onOpenMap: () => context.push(ExternalPaths.map(campaignId)),
            ),
          );
        },
    );
  }

  Future<void> _toggleFavorite(BuildContext context, WidgetRef ref) async {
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
