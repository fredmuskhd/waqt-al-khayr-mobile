import '../../../needs/domain/entities/need.dart';
import '../entities/campaign.dart';

/// Règles d'affichage dérivées des données (urgence, fin proche…).
abstract final class CampaignRules {
  /// Une campagne « se termine bientôt » dans les 7 derniers jours.
  static const endingSoonThreshold = Duration(days: 7);

  /// Sous ce taux de collecte, un besoin d'une campagne qui se termine
  /// bientôt est signalé comme urgent (amélioration de la page 05).
  static const urgentProgressThreshold = 0.5;

  static bool isEndingSoon(Campaign c, DateTime now) {
    final end = c.endDate;
    if (c.status != CampaignStatus.active || end == null) return false;
    return !end.isBefore(now) && end.difference(now) <= endingSoonThreshold;
  }

  /// Un besoin est en alerte s'il n'est pas atteint ET
  /// (marqué urgent par l'administrateur OU très en retard alors que la
  /// campagne approche de sa fin).
  static bool isNeedUrgent(Need need, Campaign campaign, DateTime now) {
    if (!need.isActive || need.isReached) return false;
    if (campaign.status.isFinished) return false;
    if (need.isUrgent) return true;
    return isEndingSoon(campaign, now) &&
        need.progress < urgentProgressThreshold;
  }
}
