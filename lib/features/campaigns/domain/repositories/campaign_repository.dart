import '../../../needs/domain/entities/need.dart';
import '../entities/campaign.dart';
import '../entities/campaign_category.dart';
import '../entities/campaign_overview.dart';
import '../services/campaign_lifecycle.dart';

/// Contrat d'accès aux campagnes.
///
/// L'interface ne connaît ni Drift ni Firebase : une implémentation distante
/// pourra être ajoutée sans toucher aux écrans (Repository Pattern).
abstract interface class CampaignRepository {
  /// Flux réactif : se met à jour à chaque modification d'une campagne ou
  /// d'un besoin (progressions actualisées automatiquement).
  Stream<List<CampaignOverview>> watchCampaigns({Set<CampaignStatus>? statuses});

  Stream<CampaignOverview?> watchCampaign(String id);

  Future<Campaign?> getCampaign(String id);

  Stream<List<CampaignCategory>> watchCategories();

  /// Crée ou met à jour une campagne ET ses besoins dans une seule
  /// transaction. Les besoins absents de [needs] mais existants en base sont
  /// supprimés (ou désactivés s'ils ont un historique).
  Future<void> saveCampaign(Campaign campaign, List<Need> needs);

  /// Applique une action de cycle de vie (suspendre, clôturer, archiver…).
  Future<void> applyAction(String id, CampaignAction action);

  /// Copie la campagne en brouillon, avec ses besoins remis à zéro.
  /// Retourne l'identifiant de la copie.
  Future<String> duplicate(String id);

  /// Une campagne ne peut être supprimée définitivement que si aucun
  /// mouvement de stock n'y est rattaché (sinon : archivage).
  Future<bool> canDelete(String id);

  Future<void> delete(String id);

  /// Programmée → en cours, en cours → terminée selon les dates.
  /// Retourne le nombre de campagnes modifiées.
  Future<int> refreshAutomaticStatuses(DateTime now);
}

/// Favoris (logique fournie à la personne 4).
abstract interface class FavoriteRepository {
  Stream<Set<String>> watchFavoriteIds(String userId);

  /// Ajoute ou retire ; retourne `true` si la campagne est désormais favorite.
  Future<bool> toggle(String userId, String campaignId);
}
