import '../../../../core/errors/domain_exception.dart';
import '../../../../core/utils/formatters.dart';
import '../entities/need_transaction.dart';

/// Mouvement de stock refusé par les règles de gestion.
class StockRuleException extends DomainException {
  const StockRuleException(super.message);
}

/// État du stock d'un besoin.
class StockState {
  const StockState({required this.received, required this.distributed});

  final double received;
  final double distributed;

  double get available => received - distributed;

  @override
  bool operator ==(Object other) =>
      other is StockState &&
      other.received == received &&
      other.distributed == distributed;

  @override
  int get hashCode => Object.hash(received, distributed);

  @override
  String toString() => 'StockState(reçu: $received, distribué: $distributed)';
}

/// Règles de gestion des mouvements de stock.
///
/// Invariant garanti : 0 ≤ distribué ≤ reçu (aucune quantité négative,
/// conception §8 règle 5).
abstract final class StockRules {
  /// Tolérance pour les erreurs d'arrondi des `double`.
  static const _epsilon = 1e-9;

  /// Calcule le nouvel état après un mouvement, ou lève
  /// [StockRuleException] si le mouvement est interdit.
  static StockState apply(
    StockState current,
    TransactionType type,
    double quantity, {
    String unit = '',
  }) {
    if (quantity.isNaN || quantity.isInfinite || quantity <= 0) {
      throw const StockRuleException(
        'La quantité doit être un nombre strictement positif.',
      );
    }
    final u = unit.isEmpty ? '' : ' $unit';

    switch (type) {
      case TransactionType.received:
      case TransactionType.adjustmentIn:
        return StockState(
          received: current.received + quantity,
          distributed: current.distributed,
        );

      case TransactionType.distributed:
        if (quantity > current.available + _epsilon) {
          throw StockRuleException(
            'Stock insuffisant : seulement ${Fmt.qty(_floor0(current.available))}$u '
            'disponible(s) pour la distribution.',
          );
        }
        return StockState(
          received: current.received,
          distributed: current.distributed + quantity,
        );

      case TransactionType.adjustmentOut:
        // On ne peut pas retirer ce qui a déjà été distribué.
        if (quantity > current.available + _epsilon) {
          throw StockRuleException(
            'Correction impossible : la quantité reçue deviendrait inférieure '
            'à la quantité déjà distribuée. Maximum : '
            '${Fmt.qty(_floor0(current.available))}$u.',
          );
        }
        return StockState(
          received: current.received - quantity,
          distributed: current.distributed,
        );
    }
  }

  /// Quantité maximale autorisée pour un type de mouvement (null = illimitée).
  static double? maxQuantity(StockState current, TransactionType type) =>
      switch (type) {
        TransactionType.distributed ||
        TransactionType.adjustmentOut =>
          _floor0(current.available),
        _ => null,
      };

  static double _floor0(double v) => v < 0 ? 0 : v;
}
