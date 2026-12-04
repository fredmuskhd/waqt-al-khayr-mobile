import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/errors/domain_exception.dart';
import '../../../../core/utils/id_generator.dart';
import '../../../campaigns/domain/entities/campaign.dart';
import '../../domain/entities/need.dart';
import '../../domain/entities/need_transaction.dart';
import '../../domain/repositories/need_repository.dart';
import '../../domain/services/stock_rules.dart';
import '../need_mappers.dart';

/// Besoins en SQLite.
class DriftNeedRepository implements NeedRepository {
  DriftNeedRepository(this._db, {DateTime Function()? clock})
      : _now = clock ?? DateTime.now;

  final AppDatabase _db;
  final DateTime Function() _now;

  @override
  Stream<List<Need>> watchNeeds(
    String campaignId, {
    bool includeInactive = false,
  }) {
    final query = _db.select(_db.needs)
      ..where((n) {
        final byCampaign = n.campaignId.equals(campaignId);
        return includeInactive ? byCampaign : byCampaign & n.isActive.equals(true);
      })
      ..orderBy([
        (n) => OrderingTerm.desc(n.isActive),
        (n) => OrderingTerm.asc(n.createdAt),
        (n) => OrderingTerm.asc(n.rowId),
      ]);
    return query.watch().map(
          (rows) => rows.map((r) => r.toEntity()).toList(growable: false),
        );
  }

  @override
  Stream<Need?> watchNeed(String id) {
    final query = _db.select(_db.needs)..where((n) => n.id.equals(id));
    return query.watchSingleOrNull().map((r) => r?.toEntity());
  }

  @override
  Future<Need?> getNeed(String id) async {
    final row = await (_db.select(_db.needs)..where((n) => n.id.equals(id)))
        .getSingleOrNull();
    return row?.toEntity();
  }

  @override
  Future<void> addNeed(Need need) async {
    final now = _now();
    await _db.into(_db.needs).insert(
          need
              .copyWith(
                id: need.id.isEmpty ? newId() : need.id,
                receivedQuantity: 0,
                distributedQuantity: 0,
                createdAt: now,
                updatedAt: now,
              )
              .toInsertCompanion(),
        );
  }

  @override
  Future<void> updateNeed(Need need) async {
    final updated = await (_db.update(_db.needs)
          ..where((n) => n.id.equals(need.id)))
        .write(need.toEditableFieldsCompanion(_now()));
    if (updated == 0) throw const DomainException('Besoin introuvable.');
  }

  @override
  Future<void> setActive(String id, {required bool active}) async {
    await (_db.update(_db.needs)..where((n) => n.id.equals(id))).write(
      NeedsCompanion(isActive: Value(active), updatedAt: Value(_now())),
    );
  }

  @override
  Future<bool> deleteOrDeactivate(String id) {
    return _db.transaction(() async {
      final count = _db.needTransactions.id.count();
      final query = _db.selectOnly(_db.needTransactions)
        ..addColumns([count])
        ..where(_db.needTransactions.needId.equals(id));
      final hasHistory = ((await query.getSingle()).read(count) ?? 0) > 0;

      if (hasHistory) {
        await setActive(id, active: false);
        return false;
      }
      await (_db.delete(_db.needs)..where((n) => n.id.equals(id))).go();
      return true;
    });
  }
}

/// Mouvements de stock en SQLite.
class DriftNeedTransactionRepository implements NeedTransactionRepository {
  DriftNeedTransactionRepository(this._db, {DateTime Function()? clock})
      : _now = clock ?? DateTime.now;

  final AppDatabase _db;
  final DateTime Function() _now;

  @override
  Future<NeedTransaction> record({
    required String needId,
    required String userId,
    required TransactionType type,
    required double quantity,
    String? note,
  }) {
    // Tout se passe dans UNE transaction SQLite (conception §8 règle 8) :
    // si une étape échoue, rien n'est enregistré.
    return _db.transaction(() async {
      final needRow = await (_db.select(_db.needs)
            ..where((n) => n.id.equals(needId)))
          .getSingleOrNull();
      if (needRow == null) {
        throw const StockRuleException('Besoin introuvable.');
      }
      if (!needRow.isActive) {
        throw const StockRuleException(
          'Ce besoin est désactivé : réactivez-le pour enregistrer un mouvement.',
        );
      }

      final campaignRow = await (_db.select(_db.campaigns)
            ..where((c) => c.id.equals(needRow.campaignId)))
          .getSingle();
      final status = CampaignStatus.fromDb(campaignRow.status);
      if (!status.acceptsStockMovements) {
        throw StockRuleException(
          'Mouvements impossibles pour une campagne '
          '${status.label.toLowerCase()}.',
        );
      }

      final cleanNote = note?.trim();
      if (type.isCorrection && (cleanNote == null || cleanNote.isEmpty)) {
        throw const StockRuleException(
          'Une correction doit être justifiée par une note.',
        );
      }

      final next = StockRules.apply(
        StockState(
          received: needRow.receivedQuantity,
          distributed: needRow.distributedQuantity,
        ),
        type,
        quantity,
        unit: needRow.unit,
      );

      final now = _now();
      await (_db.update(_db.needs)..where((n) => n.id.equals(needId))).write(
        NeedsCompanion(
          receivedQuantity: Value(next.received),
          distributedQuantity: Value(next.distributed),
          updatedAt: Value(now),
        ),
      );

      final transaction = NeedTransaction(
        id: newId(),
        needId: needId,
        userId: userId,
        type: type,
        quantity: quantity,
        note: (cleanNote == null || cleanNote.isEmpty) ? null : cleanNote,
        receivedAfter: next.received,
        distributedAfter: next.distributed,
        createdAt: now,
        needName: needRow.name,
        unit: needRow.unit,
      );

      await _db.into(_db.needTransactions).insert(
            NeedTransactionsCompanion.insert(
              id: transaction.id,
              needId: needId,
              userId: userId,
              transactionType: type.dbValue,
              quantity: quantity,
              note: Value(transaction.note),
              receivedAfter: next.received,
              distributedAfter: next.distributed,
              createdAt: now,
            ),
          );
      return transaction;
    });
  }

  JoinedSelectStatement _historyQuery() {
    return _db.select(_db.needTransactions).join([
      innerJoin(
        _db.needs,
        _db.needs.id.equalsExp(_db.needTransactions.needId),
      ),
      leftOuterJoin(
        _db.users,
        _db.users.id.equalsExp(_db.needTransactions.userId),
      ),
    ])
      ..orderBy([
        OrderingTerm.desc(_db.needTransactions.createdAt),
        // Départage les mouvements enregistrés au même instant.
        OrderingTerm.desc(_db.needTransactions.rowId),
      ]);
  }

  List<NeedTransaction> _map(List<TypedResult> rows) => [
        for (final row in rows)
          row.readTable(_db.needTransactions).toEntity(
                needName: row.readTable(_db.needs).name,
                unit: row.readTable(_db.needs).unit,
                userName: row.readTableOrNull(_db.users)?.fullName,
              ),
      ];

  @override
  Stream<List<NeedTransaction>> watchForNeed(String needId) {
    final query = _historyQuery()
      ..where(_db.needTransactions.needId.equals(needId));
    return query.watch().map(_map);
  }

  @override
  Stream<List<NeedTransaction>> watchForCampaign(String campaignId) {
    final query = _historyQuery()
      ..where(_db.needs.campaignId.equals(campaignId));
    return query.watch().map(_map);
  }
}
