import '../../../core/contracts/need_availability_reader.dart';
import '../domain/repositories/need_repository.dart';

/// Implémentation du contrat [NeedAvailabilityReader] pour le module Besoins.
///
/// Retourne le stock disponible d'un besoin : quantité reçue moins quantité
/// déjà distribuée. Un besoin introuvable ou désactivé renvoie 0.
class NeedAvailabilityReaderImpl implements NeedAvailabilityReader {
  const NeedAvailabilityReaderImpl(this._needs);

  final NeedRepository _needs;

  @override
  Future<double> getAvailableQuantity(String needId) async {
    final need = await _needs.getNeed(needId);
    if (need == null || !need.isActive) return 0;
    return need.availableStock;
  }
}
