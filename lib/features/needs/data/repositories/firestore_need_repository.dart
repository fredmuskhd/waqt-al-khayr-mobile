import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/errors/domain_exception.dart';
import '../../../../core/utils/id_generator.dart';
import '../../../campaigns/data/mappers/campaign_firestore_mappers.dart';
import '../../domain/entities/need.dart';
import '../../domain/entities/need_transaction.dart';
import '../../domain/repositories/need_repository.dart';
import '../../domain/services/stock_rules.dart';
import '../need_firestore_mappers.dart';

/// Besoins dans Firestore (collection `needs`).
class FirestoreNeedRepository implements NeedRepository {
  FirestoreNeedRepository(this._db, {DateTime Function()? clock})
      : _now = clock ?? DateTime.now;

  final FirebaseFirestore _db;
  final DateTime Function() _now;

  CollectionReference<Map<String, dynamic>> get _needs =>
      _db.collection('needs');
  CollectionReference<Map<String, dynamic>> get _transactions =>
      _db.collection('need_transactions');

  @override
  Stream<List<Need>> watchNeeds(
    String campaignId, {
    bool includeInactive = false,
  }) {
    Query<Map<String, dynamic>> query =
        _needs.where('campaignId', isEqualTo: campaignId);
    if (!includeInactive) {
      query = query.where('isActive', isEqualTo: true);
    }
    return query.snapshots().map((s) {
      final list = s.docs.map(needFromDoc).toList()
        ..sort((a, b) {
          // Actifs d'abord, puis par date de création.
          if (a.isActive != b.isActive) return a.isActive ? -1 : 1;
          final c = a.createdAt.compareTo(b.createdAt);
          return c != 0 ? c : a.id.compareTo(b.id);
        });
      return List<Need>.unmodifiable(list);
    });
  }

  @override
  Stream<Need?> watchNeed(String id) => _needs
      .doc(id)
      .snapshots()
      .map((doc) => doc.exists ? needFromDoc(doc) : null);

  @override
  Future<Need?> getNeed(String id) async {
    final doc = await _needs.doc(id).get();
    return doc.exists ? needFromDoc(doc) : null;
  }

  @override
  Future<void> addNeed(Need need) async {
    final now = _now();
    final id = need.id.isEmpty ? newId() : need.id;
    final toSave = need.copyWith(
      id: id,
      receivedQuantity: 0,
      distributedQuantity: 0,
      createdAt: now,
      updatedAt: now,
    );
    await _needs.doc(id).set(needToMap(toSave));
  }

  @override
  Future<void> updateNeed(Need need) async {
    final ref = _needs.doc(need.id);
    final snap = await ref.get();
    if (!snap.exists) throw const DomainException('Besoin introuvable.');
    await ref.update(needEditableFields(need, _now()));
  }

  @override
  Future<void> setActive(String id, {required bool active}) async {
    await _needs.doc(id).update({
      'isActive': active,
      'updatedAt': Timestamp.fromDate(_now()),
    });
  }

  @override
  Future<bool> deleteOrDeactivate(String id) async {
    final history =
        await _transactions.where('needId', isEqualTo: id).limit(1).get();
    if (history.docs.isNotEmpty) {
      await setActive(id, active: false);
      return false;
    }
    await _needs.doc(id).delete();
    return true;
  }
}

/// Mouvements de stock dans Firestore (collection `need_transactions`).
class FirestoreNeedTransactionRepository implements NeedTransactionRepository {
  FirestoreNeedTransactionRepository(this._db, {DateTime Function()? clock})
      : _now = clock ?? DateTime.now;

  final FirebaseFirestore _db;
  final DateTime Function() _now;

  CollectionReference<Map<String, dynamic>> get _needs =>
      _db.collection('needs');
  CollectionReference<Map<String, dynamic>> get _campaigns =>
      _db.collection('campaigns');
  CollectionReference<Map<String, dynamic>> get _transactions =>
      _db.collection('need_transactions');
  CollectionReference<Map<String, dynamic>> get _beneficiaries =>
      _db.collection('beneficiaries');

  /// Nom de l'auteur, copié dans le mouvement pour l'historique.
  /// Lit le nom dans users/{uid} (fullName, displayName ou name).
  Future<String?> _readUserName(String userId) async {
    try {
      final snap = await _db.collection('users').doc(userId).get();
      final d = snap.data();
      final name = d?['fullName'] ?? d?['displayName'] ?? d?['name'];
      return name is String && name.trim().isNotEmpty ? name : null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<NeedTransaction> record({
    required String needId,
    required String userId,
    required TransactionType type,
    required double quantity,
    String? note,
    String? beneficiaryId,
  }) async {
    if (type == TransactionType.distributed &&
        (beneficiaryId == null || beneficiaryId.isEmpty)) {
      throw const StockRuleException(
        'Sélectionnez un bénéficiaire pour enregistrer une distribution.',
      );
    }
    if (type != TransactionType.distributed && beneficiaryId != null) {
      throw const StockRuleException(
        'Un bénéficiaire ne peut être associé qu’à une distribution.',
      );
    }

    final userName = await _readUserName(userId);
    final needRef = _needs.doc(needId);
    final txRef = _transactions.doc(newId());
    final beneficiaryRef = beneficiaryId == null
        ? null
        : _beneficiaries.doc(beneficiaryId);

    // Transaction Firestore (équivalent de la transaction SQLite) : si une
    // étape échoue, rien n'est enregistré. Si deux mouvements arrivent en
    // même temps, Firestore rejoue automatiquement la transaction.
    return _db.runTransaction<NeedTransaction>((tx) async {
      final needSnap = await tx.get(needRef);
      if (!needSnap.exists) {
        throw const StockRuleException('Besoin introuvable.');
      }
      final need = needFromDoc(needSnap);
      if (!need.isActive) {
        throw const StockRuleException(
          'Ce besoin est désactivé : réactivez-le pour enregistrer un mouvement.',
        );
      }

      final campaignSnap = await tx.get(_campaigns.doc(need.campaignId));
      if (!campaignSnap.exists) {
        throw const StockRuleException('Campagne introuvable.');
      }
      final status = campaignFromDoc(campaignSnap).status;
      if (!status.acceptsStockMovements) {
        throw StockRuleException(
          'Mouvements impossibles pour une campagne '
          '${status.label.toLowerCase()}.',
        );
      }

      String? beneficiaryName;
      if (beneficiaryRef != null) {
        final beneficiarySnapshot = await tx.get(beneficiaryRef);
        final beneficiaryData = beneficiarySnapshot.data();
        if (!beneficiarySnapshot.exists ||
            beneficiaryData?['isActive'] != true ||
            beneficiaryData?['name'] is! String) {
          throw const StockRuleException(
            'Le bénéficiaire choisi est introuvable ou archivé.',
          );
        }
        beneficiaryName = beneficiaryData!['name'] as String;
      }

      final cleanNote = note?.trim();
      if (type.isCorrection && (cleanNote == null || cleanNote.isEmpty)) {
        throw const StockRuleException(
          'Une correction doit être justifiée par une note.',
        );
      }

      final next = StockRules.apply(
        StockState(
          received: need.receivedQuantity,
          distributed: need.distributedQuantity,
        ),
        type,
        quantity,
        unit: need.unit,
      );

      final now = _now();
      tx.update(needRef, {
        'receivedQuantity': next.received,
        'distributedQuantity': next.distributed,
        'updatedAt': Timestamp.fromDate(now),
      });

      final transaction = NeedTransaction(
        id: txRef.id,
        needId: needId,
        userId: userId,
        type: type,
        quantity: quantity,
        note: (cleanNote == null || cleanNote.isEmpty) ? null : cleanNote,
        receivedAfter: next.received,
        distributedAfter: next.distributed,
        createdAt: now,
        needName: need.name,
        unit: need.unit,
        userName: userName,
        beneficiaryId: beneficiaryId,
        beneficiaryName: beneficiaryName,
      );

      tx.set(
        txRef,
        needTransactionToMap(
          transaction,
          campaignId: need.campaignId,
          userName: userName,
        ),
      );
      return transaction;
    });
  }

  Stream<List<NeedTransaction>> _watch(Query<Map<String, dynamic>> query) {
    return query.snapshots().map((s) {
      final list = s.docs.map(needTransactionFromDoc).toList()
        ..sort((a, b) {
          // Plus récent d'abord ; l'id départage deux mouvements simultanés.
          final c = b.createdAt.compareTo(a.createdAt);
          return c != 0 ? c : b.id.compareTo(a.id);
        });
      return List<NeedTransaction>.unmodifiable(list);
    });
  }

  @override
  Stream<List<NeedTransaction>> watchForNeed(String needId) =>
      _watch(_transactions.where('needId', isEqualTo: needId));

  @override
  Stream<List<NeedTransaction>> watchForCampaign(String campaignId) =>
      _watch(_transactions.where('campaignId', isEqualTo: campaignId));
}
