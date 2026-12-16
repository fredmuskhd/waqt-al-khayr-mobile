import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/utils/formatters.dart';
import '../../../../../core/widgets/empty_state.dart';
import '../../../../campaigns/campaign_paths.dart';
import '../../../../campaigns/domain/entities/campaign.dart';
import '../../../../campaigns/domain/entities/campaign_overview.dart';
import '../../../../campaigns/presentation/providers/campaign_providers.dart';
import '../../../../campaigns/presentation/widgets/campaign_filters.dart';
import '../../../../campaigns/presentation/widgets/campaign_visuals.dart';
import '../widgets/campaign_admin_menu.dart';

/// Page 15 — Liste administrative des campagnes.
class AdminCampaignsPage extends ConsumerWidget {
  const AdminCampaignsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final campaigns = ref.watch(filteredAdminCampaignsProvider);
    final filter = ref.watch(adminCampaignFilterProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Gestion des campagnes'),
        actions: [
          CampaignSortButton(filterProvider: adminCampaignFilterProvider),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(CampaignPaths.create),
        icon: const Icon(CupertinoIcons.add),
        label: const Text('Nouvelle campagne'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: CampaignSearchField(
              filterProvider: adminCampaignFilterProvider,
            ),
          ),
          const _AdminStatusChips(),
          CategoryFilterChips(filterProvider: adminCampaignFilterProvider),
          const SizedBox(height: 4),
          Expanded(
            child: campaigns.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => ErrorState(error: e),
              data: (list) => list.isEmpty
                  ? EmptyState(
                      icon: CupertinoIcons.square_list,
                      title: filter.hasActiveFilters
                          ? 'Aucune campagne ne correspond'
                          : 'Aucune campagne pour le moment',
                      message: filter.hasActiveFilters
                          ? null
                          : 'Créez votre première action solidaire.',
                      action: filter.hasActiveFilters
                          ? OutlinedButton(
                              onPressed: ref
                                  .read(adminCampaignFilterProvider.notifier)
                                  .reset,
                              child: const Text('Réinitialiser les filtres'),
                            )
                          : null,
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                      itemCount: list.length,
                      separatorBuilder: (_, i) => const SizedBox(height: 10),
                      itemBuilder: (context, i) =>
                          AdminCampaignTile(overview: list[i]),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Filtres administratifs : brouillons, programmées, en cours, etc.
class _AdminStatusChips extends ConsumerWidget {
  const _AdminStatusChips();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected =
        ref.watch(adminCampaignFilterProvider.select((f) => f.adminStatus));
    final counts = ref.watch(adminStatusCountsProvider);
    final total = counts.values.fold<int>(0, (a, b) => a + b);
    final notifier = ref.read(adminCampaignFilterProvider.notifier);

    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          FilterChip(
            label: Text('Toutes ($total)'),
            selected: selected == null,
            showCheckmark: false,
            onSelected: (_) => notifier.setAdminStatus(null),
          ),
          for (final s in CampaignStatus.values) ...[
            const SizedBox(width: 8),
            FilterChip(
              label: Text('${_plural(s)} (${counts[s] ?? 0})'),
              selected: selected == s,
              showCheckmark: false,
              onSelected: (_) => notifier.setAdminStatus(s),
            ),
          ],
        ],
      ),
    );
  }

  static String _plural(CampaignStatus s) => switch (s) {
        CampaignStatus.draft => 'Brouillons',
        CampaignStatus.scheduled => 'Programmées',
        CampaignStatus.active => 'En cours',
        CampaignStatus.suspended => 'Suspendues',
        CampaignStatus.completed => 'Terminées',
        CampaignStatus.cancelled => 'Annulées',
        CampaignStatus.archived => 'Archivées',
      };
}

/// Ligne de la liste admin : image, nom, statut, période, progression,
/// nombre de besoins, menu d'actions.
class AdminCampaignTile extends StatelessWidget {
  const AdminCampaignTile({super.key, required this.overview});

  final CampaignOverview overview;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final c = overview.campaign;
    final urgentCount = overview.urgentNeeds(DateTime.now()).length;

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.7)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(CampaignPaths.collections(c.id)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CampaignCover(
                imagePath: c.coverImage,
                iconName: overview.category?.iconName,
                width: 64,
                height: 64,
                borderRadius: BorderRadius.circular(12),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        CampaignStatusBadge(status: c.status),
                        if (urgentCount > 0)
                          UrgentBadge(label: '$urgentCount urgent(s)'),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      Fmt.period(c.startDate, c.endDate),
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 8),
                    SoftProgressBar(value: overview.progress, height: 6),
                    const SizedBox(height: 4),
                    Text(
                      '${Fmt.percent(overview.progress)} · '
                      '${overview.needsCount} besoin(s) · '
                      '${overview.reachedNeedsCount} atteint(s)',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              CampaignAdminMenu(overview: overview),
            ],
          ),
        ),
      ),
    );
  }
}
