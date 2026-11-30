import '../../volunteer/domain/entities/volunteer_slot.dart';
import 'entities/commitment.dart';

/// Règles métier des engagements, sans dépendance à Firebase.
class CommitmentRules {
  CommitmentRules._();

  // ---------- Dons ----------

  /// Quantité encore disponible pour un besoin :
  /// objectif moins la somme des promesses actives.
  static double remainingQuantity({
    required double targetQuantity,
    required List<Commitment> needCommitments,
  }) {
    final promised = needCommitments
        .where((c) => c.isDonation && c.isActive)
        .fold<double>(0, (sum, c) => sum + (c.quantity ?? 0));
    final left = targetQuantity - promised;
    return left < 0 ? 0 : left;
  }

  /// Retourne un message d'erreur, ou null si la promesse est valide.
  static String? validateDonation({
    required double quantity,
    required double remaining,
    required bool campaignIsActive,
  }) {
    if (!campaignIsActive) {
      return 'Cette campagne n\'accepte plus d\'engagements.';
    }
    if (quantity <= 0) {
      return 'La quantité doit être supérieure à 0.';
    }
    if (quantity > remaining) {
      return 'Maximum disponible : $remaining.';
    }
    return null;
  }

  // ---------- Missions ----------

  /// Retourne un message d'erreur, ou null si la réservation est possible.
  static String? validateBooking({
    required VolunteerSlot slot,
    required List<Commitment> slotCommitments,
    required String userId,
    required bool campaignIsActive,
  }) {
    if (!campaignIsActive) {
      return 'Cette campagne n\'accepte plus d\'engagements.';
    }
    if (slot.status == SlotStatus.cancelled) {
      return 'Ce créneau a été annulé.';
    }
    final active = slotCommitments.where((c) => c.isActive).toList();
    if (slot.isFull(active.length)) {
      return 'Ce créneau est complet.';
    }
    if (active.any((c) => c.userId == userId)) {
      return 'Vous avez déjà réservé ce créneau.';
    }
    return null;
  }

  // ---------- Annulation ----------

  /// Seuls les engagements en attente ou confirmés peuvent être annulés.
  static bool canCancel(Commitment commitment) => commitment.isActive;
}