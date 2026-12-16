import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/errors/domain_exception.dart';
import '../../../../../core/widgets/confirm_dialog.dart';
import '../../../../campaigns/campaign_paths.dart';
import '../../../../campaigns/domain/entities/campaign.dart';
import '../../../../campaigns/domain/entities/campaign_overview.dart';
import '../../../../campaigns/domain/services/campaign_lifecycle.dart';
import '../../../../campaigns/presentation/providers/campaign_providers.dart';

/// Menu d'actions d'une campagne (page 15) : consulter, modifier, dupliquer,
/// suspendre, clôturer, archiver, supprimer…
class CampaignAdminMenu extends ConsumerWidget {
  const CampaignAdminMenu({
    super.key,
    required this.overview,
    this.showTrackingEntry = true,
    this.onDeleted,
  });

  final CampaignOverview overview;

  /// Masque « Suivi des collectes » quand on est déjà sur cette page.
  final bool showTrackingEntry;

  /// Appelé après une suppression (ex. pour quitter la page courante).
  final VoidCallback? onDeleted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = overview.campaign;
    final actions = CampaignLifecycle.allowedActions(c.status);

    PopupMenuItem<VoidCallback> item(
      IconData icon,
      String label,
      VoidCallback onTap, {
      bool danger = false,
    }) {
      final color = danger ? Theme.of(context).colorScheme.error : null;
      return PopupMenuItem<VoidCallback>(
        value: onTap,
        child: Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 12),
            Text(label, style: TextStyle(color: color)),
          ],
        ),
      );
    }

    return PopupMenuButton<VoidCallback>(
      tooltip: 'Actions',
      icon: const Icon(CupertinoIcons.ellipsis_vertical),
      onSelected: (callback) => callback(),
      itemBuilder: (menuContext) => [
        if (c.status != CampaignStatus.draft)
          item(CupertinoIcons.eye, 'Consulter',
              () => context.push(CampaignPaths.details(c.id))),
        if (c.status != CampaignStatus.archived)
          item(CupertinoIcons.pencil, 'Modifier',
              () => context.push(CampaignPaths.edit(c.id))),
        if (showTrackingEntry)
          item(CupertinoIcons.cube_box, 'Suivi des collectes',
              () => context.push(CampaignPaths.collections(c.id))),
        item(CupertinoIcons.list_bullet, 'Historique des mouvements',
            () => context.push(CampaignPaths.history(c.id))),
        item(CupertinoIcons.doc_on_doc, 'Dupliquer',
            () => _duplicate(context, ref)),
        if (actions.isNotEmpty) const PopupMenuDivider(),
        for (final action in actions)
          item(
            _iconFor(action),
            action.label,
            () => _apply(context, ref, action),
            danger: action == CampaignAction.cancel,
          ),
        const PopupMenuDivider(),
        item(CupertinoIcons.trash, 'Supprimer', () => _delete(context, ref),
            danger: true),
      ],
    );
  }

  static IconData _iconFor(CampaignAction a) => switch (a) {
        CampaignAction.publishNow => CupertinoIcons.paperplane,
        CampaignAction.suspend => CupertinoIcons.pause_circle,
        CampaignAction.resume => CupertinoIcons.play_circle,
        CampaignAction.complete => CupertinoIcons.checkmark_circle,
        CampaignAction.reopen => CupertinoIcons.arrow_counterclockwise,
        CampaignAction.archive => CupertinoIcons.archivebox,
        CampaignAction.unarchive => CupertinoIcons.tray_arrow_up,
        CampaignAction.cancel => CupertinoIcons.xmark_circle,
      };

  static String _confirmMessage(CampaignAction a, String title) => switch (a) {
        CampaignAction.suspend =>
          '« $title » ne sera plus ouverte aux nouveaux engagements jusqu\'à '
              'sa reprise. Les données sont conservées.',
        CampaignAction.complete =>
          'Clôturer « $title » ? Les nouveaux engagements seront bloqués. '
              'Vous pourrez encore enregistrer les réceptions et '
              'distributions en cours.',
        CampaignAction.archive =>
          '« $title » sera retirée des listes publiques. Son historique reste '
              'consultable par les administrateurs.',
        CampaignAction.cancel =>
          'Annuler « $title » ? Elle ne sera plus visible publiquement.',
        _ => 'Confirmer l\'action « ${a.label} » ?',
      };

  Future<void> _apply(
    BuildContext context,
    WidgetRef ref,
    CampaignAction action,
  ) async {
    final c = overview.campaign;
    if (action.needsConfirmation) {
      final ok = await showConfirmDialog(
        context,
        title: action.label,
        message: _confirmMessage(action, c.title),
        confirmLabel: action.label,
        destructive: action == CampaignAction.cancel,
      );
      if (!ok) return;
    }
    try {
      await ref.read(campaignRepositoryProvider).applyAction(c.id, action);
      if (context.mounted) {
        showSnack(context, 'Statut mis à jour : ${action.target.label}');
      }
    } on DomainException catch (e) {
      if (context.mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _duplicate(BuildContext context, WidgetRef ref) async {
    try {
      final copyId =
          await ref.read(campaignRepositoryProvider).duplicate(overview.campaign.id);
      if (!context.mounted) return;
      showSnack(context, 'Copie créée en brouillon');
      context.push(CampaignPaths.edit(copyId));
    } on DomainException catch (e) {
      if (context.mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(campaignRepositoryProvider);
    final c = overview.campaign;
    final canDelete = await repo.canDelete(c.id);
    if (!context.mounted) return;

    if (!canDelete) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          icon: const Icon(CupertinoIcons.archivebox),
          title: const Text('Suppression impossible'),
          content: const Text(
            'Des réceptions ou distributions ont déjà été enregistrées pour '
            'cette campagne. Pour préserver la transparence, elle ne peut '
            'pas être supprimée : clôturez-la puis archivez-la.',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Compris'),
            ),
          ],
        ),
      );
      return;
    }

    final confirmed = await showConfirmDialog(
      context,
      title: 'Supprimer la campagne ?',
      message: '« ${c.title} » et ses ${overview.needsCount} besoin(s) seront '
          'définitivement supprimés. Cette action est irréversible.',
      confirmLabel: 'Supprimer',
      destructive: true,
    );
    if (!confirmed) return;
    try {
      await repo.delete(c.id);
      onDeleted?.call();
      if (context.mounted) showSnack(context, 'Campagne supprimée');
    } on DomainException catch (e) {
      if (context.mounted) showSnack(context, e.message, error: true);
    }
  }
}
