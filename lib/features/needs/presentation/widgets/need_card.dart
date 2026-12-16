import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../core/utils/formatters.dart';
import '../../../campaigns/presentation/widgets/campaign_visuals.dart';
import '../../domain/entities/need.dart';

/// Carte d'un besoin dans la page de détails (page 06, section 3).
///
/// Pain            35 / 50
/// ███████████░░░░
/// 15 unités encore nécessaires
class NeedCard extends StatelessWidget {
  const NeedCard({
    super.key,
    required this.need,
    this.isUrgent = false,
    this.onTap,
  });

  final Need need;
  final bool isUrgent;

  /// Ouvre la fiche de contribution (null = non cliquable).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final reached = need.isReached;
    final barColor = reached
        ? CampaignColors.deepGreen
        : isUrgent
            ? CampaignColors.urgent
            : scheme.primary;

    return Material(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isUrgent
                  ? CampaignColors.urgent.withValues(alpha: 0.5)
                  : scheme.outlineVariant.withValues(alpha: 0.6),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      need.name,
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  if (isUrgent && !reached) ...[
                    const UrgentBadge(label: 'Urgent'),
                    const SizedBox(width: 8),
                  ],
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: Fmt.qty(need.receivedQuantity),
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: barColor,
                          ),
                        ),
                        TextSpan(
                          text: ' / ${Fmt.qty(need.targetQuantity)} ${need.unit}',
                        ),
                      ],
                    ),
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ),
              if (need.description != null) ...[
                const SizedBox(height: 4),
                Text(
                  need.description!,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ],
              const SizedBox(height: 10),
              SoftProgressBar(value: need.progress, color: barColor),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    reached
                        ? CupertinoIcons.checkmark_seal
                        : CupertinoIcons.cube_box,
                    size: 15,
                    color: reached ? CampaignColors.deepGreen : scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      reached
                          ? 'Objectif atteint, merci !'
                          : '${Fmt.qty(need.remainingQuantity)} ${need.unit} '
                              'encore nécessaire(s)',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: reached
                            ? CampaignColors.deepGreen
                            : scheme.onSurfaceVariant,
                        fontWeight: reached ? FontWeight.w600 : null,
                      ),
                    ),
                  ),
                  Text(
                    Fmt.percent(need.progress),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: barColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (onTap != null && !reached) ...[
                    const SizedBox(width: 4),
                    Icon(
                      CupertinoIcons.chevron_right,
                      size: 14,
                      color: scheme.onSurfaceVariant,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
