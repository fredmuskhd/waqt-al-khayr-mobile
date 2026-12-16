import '../entities/campaign.dart';

/// Actions administratives qui changent le statut d'une campagne.
enum CampaignAction {
  publishNow('Publier maintenant', CampaignStatus.active),
  suspend('Suspendre', CampaignStatus.suspended),
  resume('Reprendre', CampaignStatus.active),
  complete('Clôturer', CampaignStatus.completed),
  reopen('Rouvrir', CampaignStatus.active),
  archive('Archiver', CampaignStatus.archived),
  unarchive('Désarchiver', CampaignStatus.completed),
  cancel('Annuler la campagne', CampaignStatus.cancelled);

  const CampaignAction(this.label, this.target);

  final String label;
  final CampaignStatus target;

  /// Actions qui méritent une confirmation explicite.
  bool get needsConfirmation =>
      this == complete || this == archive || this == cancel || this == suspend;
}

/// Machine à états des campagnes.
///
/// brouillon → programmée → en cours ⇄ suspendue → terminée → archivée
abstract final class CampaignLifecycle {
  static List<CampaignAction> allowedActions(CampaignStatus status) =>
      switch (status) {
        // Un brouillon se publie depuis le formulaire (validation complète).
        CampaignStatus.draft => const [CampaignAction.cancel],
        CampaignStatus.scheduled => const [
            CampaignAction.publishNow,
            CampaignAction.cancel,
          ],
        CampaignStatus.active => const [
            CampaignAction.suspend,
            CampaignAction.complete,
          ],
        CampaignStatus.suspended => const [
            CampaignAction.resume,
            CampaignAction.complete,
            CampaignAction.cancel,
          ],
        CampaignStatus.completed => const [
            CampaignAction.reopen,
            CampaignAction.archive,
          ],
        CampaignStatus.cancelled => const [CampaignAction.archive],
        CampaignStatus.archived => const [CampaignAction.unarchive],
      };

  static bool canApply(CampaignStatus from, CampaignAction action) =>
      allowedActions(from).contains(action);

  /// Mises à jour automatiques liées au temps :
  /// - une campagne programmée démarre à sa date de début ;
  /// - une campagne en cours se termine après sa date de fin.
  /// Retourne `null` si le statut ne change pas.
  static CampaignStatus? automaticTransition(Campaign c, DateTime now) {
    if (c.status == CampaignStatus.scheduled &&
        c.startDate != null &&
        !c.startDate!.isAfter(now)) {
      final ended = c.endDate != null && c.endDate!.isBefore(now);
      return ended ? CampaignStatus.completed : CampaignStatus.active;
    }
    if (c.status == CampaignStatus.active &&
        c.endDate != null &&
        c.endDate!.isBefore(now)) {
      return CampaignStatus.completed;
    }
    return null;
  }
}
