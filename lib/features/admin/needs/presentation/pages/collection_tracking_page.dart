import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/utils/formatters.dart';
import '../../../../../core/widgets/confirm_dialog.dart';
import '../../../../../core/widgets/empty_state.dart';
import '../../../../campaigns/campaign_paths.dart';
import '../../../../campaigns/domain/entities/campaign_overview.dart';
import '../../../../campaigns/domain/services/campaign_rules.dart';
import '../../../../campaigns/presentation/providers/campaign_providers.dart';
import '../../../../campaigns/presentation/widgets/campaign_visuals.dart';
import '../../../../needs/domain/entities/need.dart';
import '../../../../needs/domain/entities/need_transaction.dart';
import '../../../../needs/presentation/providers/need_providers.dart';
import '../../../campaigns/presentation/widgets/campaign_admin_menu.dart';
import '../widgets/movement_sheet.dart';
import '../widgets/need_tracking_card.dart';

/// Page 17 — Suivi des collectes d'une campagne.
///
/// Les chiffres se mettent à jour automatiquement après chaque mouvement
/// (requêtes Drift observées).
class CollectionTrackingPage extends ConsumerWidget {
  const CollectionTrackingPage({super.key, required this.campaignId});

  final String campaignId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final campaignAsync = ref.watch(campaignDetailsProvider(campaignId));
    final needsAsync = ref.watch(adminNeedsProvider(campaignId));

    return campaignAsync.when(
      loading: () => Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Scaffold(appBar: AppBar(), body: ErrorState(error: e)),
      data: (overview) {
        if (overview == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const EmptyState(
              icon: CupertinoIcons.exclamationmark_circle,
              title: 'Campagne introuvable',
            ),
          );
        }
        final c = overview.campaign;
        final movementsAllowed = c.status.acceptsStockMovements;
        final now = DateTime.now();

        return Scaffold(
          appBar: AppBar(
            title: Text(c.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            actions: [
              IconButton(
                tooltip: 'Historique des mouvements',
                onPressed: () => context.push(CampaignPaths.history(c.id)),
                icon: const Icon(CupertinoIcons.list_bullet),
              ),
              CampaignAdminMenu(
                overview: overview,
                showTrackingEntry: false,
                onDeleted: () {
                  if (context.canPop()) context.pop();
                },
              ),
            ],
          ),
          floatingActionButton: c.status.isFinished
              ? null
              : FloatingActionButton.extended(
                  onPressed: () => context.push(CampaignPaths.newNeed(c.id)),
                  icon: const Icon(CupertinoIcons.add),
                  label: const Text('Ajouter un besoin'),
                ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              _CampaignHeader(overview: overview),
              if (!movementsAllowed) ...[
                const SizedBox(height: 12),
                _Banner(
                  text: 'Les mouvements de stock sont désactivés pour une '
                      'campagne « ${c.status.label.toLowerCase()} ».',
                ),
              ],
              const SizedBox(height: 18),
              Text(
                'Besoins et collectes',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              ...needsAsync.when<List<Widget>>(
                loading: () => const [
                  Center(child: CircularProgressIndicator()),
                ],
                error: (e, _) => [ErrorState(error: e)],
                data: (needs) => needs.isEmpty
                    ? [
                        const EmptyState(
                          icon: CupertinoIcons.cube_box,
                          title: 'Aucun besoin',
                          message: 'Ajoutez les besoins chiffrés de la '
                              'campagne (ex. 50 pains, 20 L d\'huile).',
                        ),
                      ]
                    : [
                        for (final need in needs) ...[
                          NeedTrackingCard(
                            need: need,
                            isUrgent: CampaignRules.isNeedUrgent(need, c, now),
                            movementsAllowed: movementsAllowed,
                            onMovement: (type) =>
                                _openMovement(context, need, type),
                            onEdit: () => context
                                .push(CampaignPaths.editNeed(c.id, need.id)),
                            onHistory: () => context.push(
                              CampaignPaths.history(c.id, needId: need.id),
                            ),
                            onToggleActive: () =>
                                _toggleActive(context, ref, need),
                            onDelete: () => _delete(context, ref, need),
                          ),
                          const SizedBox(height: 12),
                        ],
                      ],
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openMovement(
    BuildContext context,
    Need need,
    TransactionType type,
  ) async {
    final tx = await showMovementSheet(context, need: need, initialType: type);
    if (tx == null || !context.mounted) return;
    final sign = tx.type.sign > 0 ? '+' : '−';
    showSnack(
      context,
      '${tx.type.label} enregistrée : $sign${Fmt.qty(tx.quantity)} '
      '${need.unit} de ${need.name}',
    );
  }

  Future<void> _toggleActive(
    BuildContext context,
    WidgetRef ref,
    Need need,
  ) async {
    if (need.isActive) {
      final ok = await showConfirmDialog(
        context,
        title: 'Désactiver « ${need.name} » ?',
        message: 'Le besoin ne sera plus affiché aux donateurs. Son historique '
            'est conservé et vous pourrez le réactiver.',
        confirmLabel: 'Désactiver',
      );
      if (!ok) return;
    }
    await ref
        .read(needRepositoryProvider)
        .setActive(need.id, active: !need.isActive);
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, Need need) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Supprimer « ${need.name} » ?',
      message: need.receivedQuantity > 0 || need.distributedQuantity > 0
          ? 'Ce besoin possède un historique : il sera désactivé plutôt que '
              'supprimé, pour préserver la traçabilité.'
          : 'Le besoin sera définitivement supprimé.',
      confirmLabel: 'Supprimer',
      destructive: true,
    );
    if (!ok) return;
    final deleted =
        await ref.read(needRepositoryProvider).deleteOrDeactivate(need.id);
    if (context.mounted) {
      showSnack(
        context,
        deleted ? 'Besoin supprimé' : 'Besoin désactivé (historique conservé)',
      );
    }
  }
}

class _CampaignHeader extends StatelessWidget {
  const _CampaignHeader({required this.overview});

  final CampaignOverview overview;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = overview.campaign;
    final urgent = overview.urgentNeeds(DateTime.now()).length;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: CampaignColors.ivory,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CampaignStatusBadge(status: c.status),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  Fmt.period(c.startDate, c.endDate),
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                Fmt.percent(overview.progress),
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: CampaignColors.deepGreen,
                ),
              ),
              const SizedBox(width: 8),
              const Padding(
                padding: EdgeInsets.only(bottom: 6),
                child: Text('collecté (reçu / objectif)'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SoftProgressBar(
            value: overview.progress,
            height: 10,
            color: CampaignColors.green,
            backgroundColor: Colors.white,
          ),
          const SizedBox(height: 12),
          Text(
            '${overview.needsCount} besoin(s) actif(s) · '
            '${overview.reachedNeedsCount} atteint(s) · $urgent urgent(s)',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(CupertinoIcons.info_circle),
          const SizedBox(width: 8),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}
