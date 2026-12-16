import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/utils/formatters.dart';
import '../../../../../core/widgets/empty_state.dart';
import '../../../../campaigns/presentation/providers/campaign_providers.dart';
import '../../../../campaigns/presentation/widgets/campaign_visuals.dart';
import '../../../../needs/domain/entities/need_transaction.dart';
import '../../../../needs/presentation/providers/need_providers.dart';
import '../widgets/movement_sheet.dart';

/// Historique des mouvements de stock d'une campagne (traçabilité).
///
/// Chaque ligne indique le type, la quantité, l'auteur, la date, la note et
/// l'état du stock après le mouvement (ancienne → nouvelle valeur pour une
/// correction).
class MovementsHistoryPage extends ConsumerStatefulWidget {
  const MovementsHistoryPage({
    super.key,
    required this.campaignId,
    this.needId,
  });

  final String campaignId;

  /// Filtre initial sur un besoin (optionnel).
  final String? needId;

  @override
  ConsumerState<MovementsHistoryPage> createState() =>
      _MovementsHistoryPageState();
}

class _MovementsHistoryPageState extends ConsumerState<MovementsHistoryPage> {
  TransactionType? _type;
  late String? _needId = widget.needId;

  @override
  Widget build(BuildContext context) {
    final movements = ref.watch(campaignMovementsProvider(widget.campaignId));
    final title = ref
        .watch(campaignDetailsProvider(widget.campaignId))
        .value
        ?.campaign
        .title;
    final needs = ref.watch(adminNeedsProvider(widget.campaignId)).value ?? [];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Historique des mouvements'),
        bottom: title == null
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(24),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ),
      ),
      body: Column(
        children: [
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              children: [
                FilterChip(
                  label: const Text('Tous'),
                  selected: _type == null,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _type = null),
                ),
                for (final t in TransactionType.values) ...[
                  const SizedBox(width: 8),
                  FilterChip(
                    avatar: Icon(movementIcon(t), size: 16),
                    label: Text(t.label),
                    selected: _type == t,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _type = t),
                  ),
                ],
              ],
            ),
          ),
          if (needs.length > 1)
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                children: [
                  ChoiceChip(
                    label: const Text('Tous les besoins'),
                    selected: _needId == null,
                    onSelected: (_) => setState(() => _needId = null),
                  ),
                  for (final n in needs) ...[
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: Text(n.name),
                      selected: _needId == n.id,
                      onSelected: (_) => setState(() => _needId = n.id),
                    ),
                  ],
                ],
              ),
            ),
          Expanded(
            child: movements.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => ErrorState(error: e),
              data: (all) {
                final list = all
                    .where((m) => _type == null || m.type == _type)
                    .where((m) => _needId == null || m.needId == _needId)
                    .toList();
                if (list.isEmpty) {
                  return const EmptyState(
                    icon: CupertinoIcons.list_bullet,
                    title: 'Aucun mouvement',
                    message: 'Les réceptions, distributions et corrections '
                        'apparaîtront ici.',
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: list.length,
                  separatorBuilder: (_, i) => const Divider(height: 1),
                  itemBuilder: (context, i) => _MovementTile(movement: list[i]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _MovementTile extends StatelessWidget {
  const _MovementTile({required this.movement});

  final NeedTransaction movement;

  Color _color(BuildContext context) => switch (movement.type) {
        TransactionType.received => Theme.of(context).colorScheme.primary,
        TransactionType.distributed => CampaignColors.gold,
        TransactionType.adjustmentIn ||
        TransactionType.adjustmentOut =>
          const Color(0xFF6B7280),
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final m = movement;
    final color = _color(context);
    final unit = m.unit ?? '';
    final sign = m.type.sign > 0 ? '+' : '−';

    final details = <String>[
      m.type.label,
      'par ${m.userName ?? 'administrateur inconnu'}',
      if (m.beneficiaryName != null) 'bénéficiaire : ${m.beneficiaryName}',
      Fmt.dateTime(m.createdAt),
    ].join(' · ');

    final stockLine = m.type.isCorrection
        ? 'Reçus : ${Fmt.qty(m.receivedBefore)} → ${Fmt.qty(m.receivedAfter)} $unit'
        : 'Après : reçus ${Fmt.qty(m.receivedAfter)} · distribués '
            '${Fmt.qty(m.distributedAfter)} $unit';

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 6),
      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: 0.12),
        foregroundColor: color,
        child: Icon(movementIcon(m.type), size: 20),
      ),
      title: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$sign${Fmt.qty(m.quantity)} $unit',
              style: TextStyle(color: color, fontWeight: FontWeight.w800),
            ),
            TextSpan(text: '  ${m.needName ?? ''}'),
          ],
        ),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 2),
          Text(details, style: theme.textTheme.bodySmall),
          Text(stockLine, style: theme.textTheme.bodySmall),
          if (m.note != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '« ${m.note} »',
                style: theme.textTheme.bodySmall
                    ?.copyWith(fontStyle: FontStyle.italic),
              ),
            ),
        ],
      ),
    );
  }
}
