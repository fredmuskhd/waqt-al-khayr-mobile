import '../../../needs/domain/entities/need.dart';
import '../services/campaign_rules.dart';
import 'campaign.dart';
import 'campaign_category.dart';

/// Campagne + catégorie + besoins actifs : tout ce qu'il faut pour afficher
/// une carte ou une page de détails, sans requête supplémentaire.
class CampaignOverview {
  const CampaignOverview({
    required this.campaign,
    required this.needs,
    this.category,
  });

  final Campaign campaign;
  final CampaignCategory? category;

  /// Besoins actifs uniquement.
  final List<Need> needs;

  int get needsCount => needs.length;

  int get reachedNeedsCount => needs.where((n) => n.isReached).length;

  /// Progression globale = moyenne des progressions de chaque besoin.
  ///
  /// On fait une moyenne des pourcentages (et non une somme des quantités) car
  /// les unités diffèrent : additionner des pains et des litres n'a pas de sens.
  double get progress {
    if (needs.isEmpty) return 0;
    final total = needs.fold<double>(0, (sum, n) => sum + n.progress);
    return total / needs.length;
  }

  List<Need> urgentNeeds(DateTime now) => needs
      .where((n) => CampaignRules.isNeedUrgent(n, campaign, now))
      .toList();

  bool hasUrgentNeed(DateTime now) =>
      needs.any((n) => CampaignRules.isNeedUrgent(n, campaign, now));

  bool isEndingSoon(DateTime now) => CampaignRules.isEndingSoon(campaign, now);

  CampaignOverview copyWith({
    Campaign? campaign,
    CampaignCategory? Function()? category,
    List<Need>? needs,
  }) =>
      CampaignOverview(
        campaign: campaign ?? this.campaign,
        category: category != null ? category() : this.category,
        needs: needs ?? this.needs,
      );
}
