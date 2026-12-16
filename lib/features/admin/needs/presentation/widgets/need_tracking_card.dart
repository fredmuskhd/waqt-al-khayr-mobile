import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../../core/utils/formatters.dart';
import '../../../../campaigns/presentation/widgets/campaign_visuals.dart';
import '../../../../needs/domain/entities/need.dart';
import '../../../../needs/domain/entities/need_transaction.dart';

/// Carte de suivi d'un besoin côté administrateur (page 17) :
/// objectif, reçus, distribués, en stock, restant + actions de stock.
class NeedTrackingCard extends StatelessWidget {
  const NeedTrackingCard({
    super.key,
    required this.need,
    required this.movementsAllowed,
    required this.onMovement,
    required this.onEdit,
    required this.onHistory,
    required this.onToggleActive,
    required this.onDelete,
    this.isUrgent = false,
  });

  final Need need;
  final bool isUrgent;

  /// false pour une campagne brouillon, annulée ou archivée.
  final bool movementsAllowed;
  final ValueChanged<TransactionType> onMovement;
  final VoidCallback onEdit;
  final VoidCallback onHistory;
  final VoidCallback onToggleActive;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final enabled = movementsAllowed && need.isActive;

    return Opacity(
      opacity: need.isActive ? 1 : 0.6,
      child: Card(
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: isUrgent
                ? CampaignColors.urgent.withValues(alpha: 0.5)
                : scheme.outlineVariant,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 4, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          need.name,
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        if (isUrgent) const UrgentBadge(label: 'Urgent'),
                        if (!need.isActive)
                          const Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text('Désactivé'),
                          ),
                        if (need.isReached)
                          const Icon(
                            CupertinoIcons.checkmark_seal_fill,
                            color: CampaignColors.deepGreen,
                            size: 18,
                          ),
                      ],
                    ),
                  ),
                  PopupMenuButton<VoidCallback>(
                    icon: const Icon(CupertinoIcons.ellipsis_vertical),
                    onSelected: (cb) => cb(),
                    itemBuilder: (menuContext) => [
                      PopupMenuItem(
                        value: onEdit,
                        child: const Text('Modifier le besoin'),
                      ),
                      PopupMenuItem(
                        value: onHistory,
                        child: const Text('Historique des mouvements'),
                      ),
                      PopupMenuItem(
                        value: onToggleActive,
                        child: Text(need.isActive ? 'Désactiver' : 'Réactiver'),
                      ),
                      PopupMenuItem(
                        value: onDelete,
                        child: Text(
                          'Supprimer',
                          style: TextStyle(color: scheme.error),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        _Metric('Objectif', need.targetQuantity, need.unit),
                        _Metric('Reçus', need.receivedQuantity, need.unit,
                            color: scheme.primary),
                        _Metric('Distribués', need.distributedQuantity, need.unit,
                            color: CampaignColors.gold),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _Metric('En stock', need.availableStock, need.unit),
                        _Metric('À collecter', need.remainingQuantity, need.unit,
                            color: need.remainingQuantity > 0
                                ? CampaignColors.urgent
                                : CampaignColors.deepGreen),
                        const Expanded(child: SizedBox()),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _LabeledBar(
                      label: 'Collecte',
                      value: need.progress,
                      color: scheme.primary,
                    ),
                    const SizedBox(height: 6),
                    _LabeledBar(
                      label: 'Distribution',
                      value: need.distributionProgress,
                      color: CampaignColors.gold,
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.tonalIcon(
                          onPressed: enabled
                              ? () => onMovement(TransactionType.received)
                              : null,
                          icon: const Icon(CupertinoIcons.tray_arrow_down, size: 18),
                          label: const Text('Réception'),
                        ),
                        FilledButton.tonalIcon(
                          onPressed: enabled && need.availableStock > 0
                              ? () => onMovement(TransactionType.distributed)
                              : null,
                          icon: const Icon(CupertinoIcons.tray_arrow_up, size: 18),
                          label: const Text('Distribution'),
                        ),
                        OutlinedButton.icon(
                          onPressed: enabled
                              ? () => onMovement(TransactionType.adjustmentIn)
                              : null,
                          icon: const Icon(CupertinoIcons.wrench, size: 18),
                          label: const Text('Correction'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value, this.unit, {this.color});

  final String label;
  final double value;
  final String unit;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.labelSmall),
          Text(
            '${Fmt.qty(value)} $unit',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _LabeledBar extends StatelessWidget {
  const _LabeledBar({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall;
    return Row(
      children: [
        SizedBox(width: 82, child: Text(label, style: style)),
        Expanded(child: SoftProgressBar(value: value, height: 6, color: color)),
        SizedBox(
          width: 44,
          child: Text(
            Fmt.percent(value),
            textAlign: TextAlign.end,
            style: style,
          ),
        ),
      ],
    );
  }
}
