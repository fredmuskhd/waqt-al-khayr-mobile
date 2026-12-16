import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../core/utils/formatters.dart';
import '../../domain/entities/campaign.dart';
import '../../domain/entities/campaign_overview.dart';
import 'campaign_visuals.dart';

/// Carte de campagne de l'espace public (page 05).
class CampaignCard extends StatelessWidget {
  const CampaignCard({
    super.key,
    required this.overview,
    required this.onTap,
    this.distanceKm,
    this.isFavorite = false,
    this.onToggleFavorite,
  });

  final CampaignOverview overview;
  final VoidCallback onTap;
  final double? distanceKm;
  final bool isFavorite;
  final VoidCallback? onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final c = overview.campaign;
    final now = DateTime.now();
    final urgent = overview.hasUrgentNeed(now);
    final muted = theme.textTheme.bodySmall
        ?.copyWith(color: scheme.onSurfaceVariant);

    return Card(
      elevation: 0,
      color: scheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                CampaignCover(
                  imagePath: c.coverImage,
                  iconName: overview.category?.iconName,
                  height: 150,
                ),
                Positioned(
                  left: 12,
                  top: 12,
                  child: Wrap(
                    spacing: 6,
                    children: [
                      CampaignStatusBadge(status: c.status, onImage: true),
                      if (urgent) const UrgentBadge(),
                    ],
                  ),
                ),
                if (onToggleFavorite != null)
                  Positioned(
                    right: 6,
                    top: 6,
                    child: IconButton.filledTonal(
                      tooltip: isFavorite
                          ? 'Retirer des favoris'
                          : 'Ajouter aux favoris',
                      onPressed: onToggleFavorite,
                      icon: Icon(
                        isFavorite
                            ? CupertinoIcons.heart_fill
                            : CupertinoIcons.heart,
                        color: isFavorite ? CampaignColors.urgent : null,
                      ),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (overview.category != null)
                    Text(
                      overview.category!.name.toUpperCase(),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: CampaignColors.gold,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    c.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  if (c.description.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      c.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: muted,
                    ),
                  ],
                  const SizedBox(height: 10),
                  _InfoLine(
                    icon: CupertinoIcons.calendar,
                    text: Fmt.period(c.startDate, c.endDate),
                    trailing: c.status == CampaignStatus.active
                        ? Fmt.daysLeft(c.endDate, now)
                        : null,
                  ),
                  if (c.locationName != null) ...[
                    const SizedBox(height: 4),
                    _InfoLine(
                      icon: CupertinoIcons.location,
                      text: c.locationName!,
                      trailing:
                          distanceKm == null ? null : Fmt.distance(distanceKm!),
                    ),
                  ],
                  const SizedBox(height: 12),
                  SoftProgressBar(value: overview.progress),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Text(
                        Fmt.percent(overview.progress),
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${overview.reachedNeedsCount}/${overview.needsCount} '
                          'besoins atteints',
                          style: muted,
                        ),
                      ),
                      TextButton(
                        onPressed: onTap,
                        child: const Text('Consulter'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.text, this.trailing});

  final IconData icon;
  final String text;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurfaceVariant;
    return Row(
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(color: color),
          ),
        ),
        if (trailing != null && trailing!.isNotEmpty)
          Text(
            trailing!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
      ],
    );
  }
}
