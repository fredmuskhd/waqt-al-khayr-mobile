import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../core/utils/formatters.dart';
import '../../../needs/domain/entities/need.dart';
import '../../../needs/presentation/widgets/need_card.dart';
import '../../domain/entities/campaign.dart';
import '../../domain/entities/campaign_overview.dart';
import '../../domain/services/campaign_rules.dart';
import 'campaign_visuals.dart';

/// Contenu de la page de détails (page 06).
///
/// Partagé entre la vraie page de détails et l'aperçu avant publication :
/// l'administrateur voit exactement ce que verront les donateurs.
class CampaignDetailsView extends StatelessWidget {
  const CampaignDetailsView({
    super.key,
    required this.overview,
    this.isPreview = false,
    this.isFavorite = false,
    this.onToggleFavorite,
    this.onShare,
    this.onNeedTap,
    this.onContribute,
    this.onVolunteer,
    this.onOpenMap,
    this.bottomBanner,
  });

  final CampaignOverview overview;
  final bool isPreview;
  final bool isFavorite;
  final VoidCallback? onToggleFavorite;
  final VoidCallback? onShare;
  final ValueChanged<Need>? onNeedTap;
  final VoidCallback? onContribute;
  final VoidCallback? onVolunteer;
  final VoidCallback? onOpenMap;

  /// Bandeau optionnel au-dessus de l'image (ex. « Aperçu »).
  final Widget? bottomBanner;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final c = overview.campaign;
    final now = DateTime.now();
    final urgentNeeds = overview.urgentNeeds(now);
    final canCommit = c.status.acceptsCommitments && !isPreview;

    return CustomScrollView(
      slivers: [
        SliverAppBar(
          pinned: true,
          expandedHeight: 240,
          foregroundColor: Colors.white,
          backgroundColor: CampaignColors.deepGreen,
          actions: [
            if (onShare != null)
              IconButton(
                tooltip: 'Partager',
                onPressed: onShare,
                icon: const Icon(CupertinoIcons.share),
              ),
            if (onToggleFavorite != null)
              IconButton(
                tooltip: isFavorite ? 'Retirer des favoris' : 'Ajouter aux favoris',
                onPressed: onToggleFavorite,
                icon: Icon(
                  isFavorite ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
                ),
              ),
          ],
          flexibleSpace: FlexibleSpaceBar(
            background: Stack(
              fit: StackFit.expand,
              children: [
                CampaignCover(
                  imagePath: c.coverImage,
                  iconName: overview.category?.iconName,
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.black38, Colors.transparent, Colors.black45],
                    ),
                  ),
                ),
                if (bottomBanner != null)
                  Positioned(left: 0, right: 0, bottom: 0, child: bottomBanner!),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          sliver: SliverList.list(
            children: [
              // --- Section 1 : présentation -----------------------------------
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  CampaignStatusBadge(status: c.status),
                  if (overview.category != null)
                    Chip(
                      visualDensity: VisualDensity.compact,
                      avatar: Icon(
                        CategoryIcons.of(overview.category!.iconName),
                        size: 16,
                      ),
                      label: Text(overview.category!.name),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                c.title,
                style: theme.textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              _IconText(
                icon: CupertinoIcons.calendar,
                text: Fmt.period(c.startDate, c.endDate),
                emphasis: c.status == CampaignStatus.active
                    ? Fmt.daysLeft(c.endDate, now)
                    : null,
              ),
              if (c.locationName != null) ...[
                const SizedBox(height: 6),
                _IconText(icon: CupertinoIcons.location, text: c.locationName!),
              ],
              if (c.description.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(c.description, style: theme.textTheme.bodyLarge),
              ],

              // --- Alertes besoins urgents ------------------------------------
              if (urgentNeeds.isNotEmpty) ...[
                const SizedBox(height: 20),
                UrgentNeedsBanner(
                  needs: urgentNeeds,
                  endingSoon: CampaignRules.isEndingSoon(c, now),
                ),
              ],

              // --- Section 2 : objectif et progression -------------------------
              const SizedBox(height: 20),
              _ProgressSummary(overview: overview),

              // --- Section 3 : besoins ----------------------------------------
              const SizedBox(height: 24),
              const _SectionTitle('Besoins de la campagne'),
              const SizedBox(height: 10),
              if (overview.needs.isEmpty)
                Text(
                  'Aucun besoin n\'a encore été défini.',
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: scheme.onSurfaceVariant),
                )
              else
                for (final need in overview.needs) ...[
                  NeedCard(
                    need: need,
                    isUrgent: CampaignRules.isNeedUrgent(need, c, now),
                    onTap: canCommit && !need.isReached && onNeedTap != null
                        ? () => onNeedTap!(need)
                        : null,
                  ),
                  const SizedBox(height: 10),
                ],

              // --- Informations de collecte ------------------------------------
              const SizedBox(height: 14),
              const _SectionTitle('Informations de collecte'),
              const SizedBox(height: 10),
              _CollectionInfoCard(campaign: c, onOpenMap: onOpenMap),

              // --- Section 7 : actions ----------------------------------------
              const SizedBox(height: 24),
              if (c.status == CampaignStatus.completed)
                const _InfoBox(
                  icon: CupertinoIcons.checkmark_seal,
                  text: 'Cette campagne est terminée. Merci à tous les '
                      'donateurs et bénévoles pour leur participation !',
                )
              else if (c.status == CampaignStatus.scheduled)
                _InfoBox(
                  icon: CupertinoIcons.clock,
                  text: 'Cette campagne démarre le ${Fmt.date(c.startDate)}. '
                      'Ajoutez-la à vos favoris pour être prévenu.',
                )
              else if (c.status == CampaignStatus.suspended)
                const _InfoBox(
                  icon: CupertinoIcons.pause_circle,
                  text: 'Cette campagne est temporairement suspendue.',
                )
              else ...[
                FilledButton.icon(
                  onPressed: canCommit ? onContribute : null,
                  icon: const Icon(CupertinoIcons.gift),
                  label: const Text('Contribuer'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: canCommit ? onVolunteer : null,
                  icon: const Icon(CupertinoIcons.hand_raised),
                  label: const Text('Devenir bénévole'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Alerte « besoins urgents » (page 05 / 06).
class UrgentNeedsBanner extends StatelessWidget {
  const UrgentNeedsBanner({
    super.key,
    required this.needs,
    this.endingSoon = false,
  });

  final List<Need> needs;
  final bool endingSoon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final names = needs.map((n) => n.name).join(', ');
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: CampaignColors.urgent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: CampaignColors.urgent.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(CupertinoIcons.flame, color: CampaignColors.urgent),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  needs.length == 1 ? 'Besoin urgent' : 'Besoins urgents',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: CampaignColors.urgent,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  endingSoon
                      ? 'La campagne se termine bientôt et il manque encore : $names.'
                      : 'Votre aide est particulièrement attendue pour : $names.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressSummary extends StatelessWidget {
  const _ProgressSummary({required this.overview});

  final CampaignOverview overview;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: CampaignColors.ivory,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                Fmt.percent(overview.progress),
                style: theme.textTheme.displaySmall?.copyWith(
                  color: CampaignColors.deepGreen,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    'de progression globale\n(quantités réellement reçues)',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SoftProgressBar(
            value: overview.progress,
            height: 12,
            color: CampaignColors.green,
            backgroundColor: Colors.white,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _Stat(label: 'Besoins', value: '${overview.needsCount}'),
              _Stat(label: 'Atteints', value: '${overview.reachedNeedsCount}'),
              _Stat(
                label: 'Restants',
                value: '${overview.needsCount - overview.reachedNeedsCount}',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
              color: CampaignColors.deepGreen,
            ),
          ),
          Text(label, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _CollectionInfoCard extends StatelessWidget {
  const _CollectionInfoCard({required this.campaign, this.onOpenMap});

  final Campaign campaign;
  final VoidCallback? onOpenMap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final c = campaign;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _IconText(
            icon: CupertinoIcons.location_solid,
            text: c.locationName ?? 'Lieu à préciser',
            bold: true,
          ),
          if (c.address != null) ...[
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(left: 24),
              child: Text(c.address!, style: theme.textTheme.bodySmall),
            ),
          ],
          const SizedBox(height: 10),
          _IconText(
            icon: CupertinoIcons.time,
            text: 'Du ${Fmt.dateTime(c.startDate)}\nau ${Fmt.dateTime(c.endDate)}',
          ),
          if (c.hasCoordinates) ...[
            const SizedBox(height: 10),
            _IconText(
              icon: CupertinoIcons.map,
              text: '${c.latitude!.toStringAsFixed(4)}, '
                  '${c.longitude!.toStringAsFixed(4)}',
            ),
            if (onOpenMap != null) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: onOpenMap,
                  icon: const Icon(CupertinoIcons.map_pin_ellipse),
                  label: const Text('Voir sur la carte'),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _IconText extends StatelessWidget {
  const _IconText({
    required this.icon,
    required this.text,
    this.emphasis,
    this.bold = false,
  });

  final IconData icon;
  final String text;
  final String? emphasis;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 17, color: theme.colorScheme.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: theme.textTheme.bodyMedium
                ?.copyWith(fontWeight: bold ? FontWeight.w700 : null),
          ),
        ),
        if (emphasis != null && emphasis!.isNotEmpty)
          Text(
            emphasis!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: CampaignColors.urgent,
              fontWeight: FontWeight.w700,
            ),
          ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: Theme.of(context)
            .textTheme
            .titleMedium
            ?.copyWith(fontWeight: FontWeight.w800),
      );
}

class _InfoBox extends StatelessWidget {
  const _InfoBox({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, color: scheme.primary),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}
