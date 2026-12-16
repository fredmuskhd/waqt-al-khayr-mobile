import '../entities/need.dart';
import '../entities/need_transaction.dart';

abstract interface class NeedRepository {
  Stream<List<Need>> watchNeeds(String campaignId, {bool includeInactive = false});

  Stream<Need?> watchNeed(String id);

  Future<Need?> getNeed(String id);

  /// Ajoute un besoin à une campagne existante.
  Future<void> addNeed(Need need);

  /// Modifie nom, description, objectif, unité, urgence.
  /// Les quantités reçues / distribuées ne sont jamais modifiées ici.
  Future<void> updateNeed(Need need);

  Future<void> setActive(String id, {required bool active});

  /// Suppression définitive si aucun mouvement ; sinon désactivation.
  /// Retourne `true` si le besoin a été supprimé, `false` s'il a été désactivé.
  Future<bool> deleteOrDeactivate(String id);
}

abstract interface class NeedTransactionRepository {
  /// Enregistre un mouvement de stock dans une transaction SQLite :
  /// vérification des règles, mise à jour du besoin, ajout à l'historique.
  /// Lève `StockRuleException` si le mouvement est refusé.
  Future<NeedTransaction> record({
    required String needId,
    required String userId,
    required TransactionType type,
    required double quantity,
    String? note,
    String? beneficiaryId,
  });

  Stream<List<NeedTransaction>> watchForNeed(String needId);

  /// Historique complet d'une campagne (avec nom du besoin et de l'auteur).
  Stream<List<NeedTransaction>> watchForCampaign(String campaignId);
}
