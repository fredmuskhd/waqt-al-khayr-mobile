import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/domain_exception.dart';
import '../../../../core/session/current_user_provider.dart';
import '../../data/repositories/firestore_need_repository.dart';
import '../../domain/entities/need.dart';
import '../../domain/entities/need_transaction.dart';
import '../../domain/repositories/need_repository.dart';

final needRepositoryProvider = Provider<NeedRepository>(
  (ref) => FirestoreNeedRepository(FirebaseFirestore.instance),
);

final needTransactionRepositoryProvider = Provider<NeedTransactionRepository>(
  (ref) => FirestoreNeedTransactionRepository(FirebaseFirestore.instance),
);

/// Tous les besoins d'une campagne, actifs ET désactivés (espace admin).
final adminNeedsProvider = StreamProvider.family<List<Need>, String>(
  (ref, campaignId) => ref
      .watch(needRepositoryProvider)
      .watchNeeds(campaignId, includeInactive: true),
);

final needProvider = StreamProvider.family<Need?, String>(
  (ref, needId) => ref.watch(needRepositoryProvider).watchNeed(needId),
);

/// Historique des mouvements d'une campagne (plus récent d'abord).
final campaignMovementsProvider =
    StreamProvider.family<List<NeedTransaction>, String>(
  (ref, campaignId) => ref
      .watch(needTransactionRepositoryProvider)
      .watchForCampaign(campaignId),
);

/// Enregistrement d'un mouvement par l'administrateur connecté.
///
/// Chaque mouvement est associé à l'administrateur (exigence de traçabilité).
class StockMovementService {
  StockMovementService(this._repository, this._user);

  final NeedTransactionRepository _repository;
  final SessionUser _user;

  Future<NeedTransaction> record({
    required String needId,
    required TransactionType type,
    required double quantity,
    String? note,
    String? beneficiaryId,
  }) async {
    if (!_user.isAdmin) {
      throw const DomainException(
        'Seul un administrateur peut enregistrer un mouvement de stock.',
      );
    }
    return _repository.record(
      needId: needId,
      userId: _user.id,
      type: type,
      quantity: quantity,
      note: note,
      beneficiaryId: beneficiaryId,
    );
  }
}

final stockMovementServiceProvider = Provider<StockMovementService>(
  (ref) => StockMovementService(
    ref.watch(needTransactionRepositoryProvider),
    ref.watch(currentUserProvider),
  ),
);
