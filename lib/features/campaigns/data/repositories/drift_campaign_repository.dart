import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/errors/domain_exception.dart';
import '../../../../core/utils/id_generator.dart';
import '../../../needs/data/need_mappers.dart';
import '../../../needs/domain/entities/need.dart';
import '../../domain/entities/campaign.dart';
import '../../domain/entities/campaign_category.dart';
import '../../domain/entities/campaign_overview.dart';
import '../../domain/repositories/campaign_repository.dart';
import '../../domain/services/campaign_lifecycle.dart';
import '../mappers/campaign_mappers.dart';

/// Implémentation SQLite (Drift) du [CampaignRepository].
class DriftCampaignRepository implements CampaignRepository {
  DriftCampaignRepository(this._db, {DateTime Function()? clock})
      : _now = clock ?? DateTime.now;

  final AppDatabase _db;
  final DateTime Function() _now;

  // ---------------------------------------------------------------------------
  // Lecture
  // ---------------------------------------------------------------------------

  /// Une seule requête (campaigns ⟕ categories ⟕ needs actifs) observée par
  /// Drift : toute modification d'une de ces tables ré-émet la liste, ce qui
  /// actualise automatiquement les barres de progression.
  JoinedSelectStatement _overviewQuery() {
    return _db.select(_db.campaigns).join([
      leftOuterJoin(
        _db.categories,
        _db.categories.id.equalsExp(_db.campaigns.categoryId),
      ),
      leftOuterJoin(
        _db.needs,
        _db.needs.campaignId.equalsExp(_db.campaigns.id) &
            _db.needs.isActive.equals(true),
      ),
    ])
      ..orderBy([
        OrderingTerm.desc(_db.campaigns.updatedAt),
        OrderingTerm.asc(_db.needs.createdAt),
        OrderingTerm.asc(_db.needs.rowId),
      ]);
  }

  List<CampaignOverview> _group(List<TypedResult> rows) {
    final campaigns = <String, Campaign>{};
    final categories = <String, CampaignCategory?>{};
    final needs = <String, List<Need>>{};

    for (final row in rows) {
      final c = row.readTable(_db.campaigns);
      campaigns.putIfAbsent(c.id, c.toEntity);
      categories.putIfAbsent(
        c.id,
        () => row.readTableOrNull(_db.categories)?.toEntity(),
      );
      final list = needs.putIfAbsent(c.id, () => <Need>[]);
      final n = row.readTableOrNull(_db.needs);
      if (n != null) list.add(n.toEntity());
    }

    return [
      for (final entry in campaigns.entries)
        CampaignOverview(
          campaign: entry.value,
          category: categories[entry.key],
          needs: List.unmodifiable(needs[entry.key]!),
        ),
    ];
  }

  @override
  Stream<List<CampaignOverview>> watchCampaigns({
    Set<CampaignStatus>? statuses,
  }) {
    final query = _overviewQuery();
    if (statuses != null) {
      query.where(
        _db.campaigns.status.isIn(statuses.map((s) => s.dbValue)),
      );
    }
    return query.watch().map(_group);
  }

  @override
  Stream<CampaignOverview?> watchCampaign(String id) {
    final query = _overviewQuery()..where(_db.campaigns.id.equals(id));
    return query.watch().map((rows) {
      final list = _group(rows);
      return list.isEmpty ? null : list.first;
    });
  }

  @override
  Future<Campaign?> getCampaign(String id) async {
    final row = await (_db.select(_db.campaigns)
          ..where((c) => c.id.equals(id)))
        .getSingleOrNull();
    return row?.toEntity();
  }

  @override
  Stream<List<CampaignCategory>> watchCategories() {
    final query = _db.select(_db.categories)
      ..where((c) => c.isActive.equals(true))
      ..orderBy([(c) => OrderingTerm.asc(c.position)]);
    return query.watch().map(
          (rows) => rows.map((r) => r.toEntity()).toList(growable: false),
        );
  }

  // ---------------------------------------------------------------------------
  // Écriture
  // ---------------------------------------------------------------------------

  @override
  Future<void> saveCampaign(Campaign campaign, List<Need> needs) {
    return _db.transaction(() async {
      final now = _now();
      final existing = await getCampaign(campaign.id);

      await _db.into(_db.campaigns).insertOnConflictUpdate(
            campaign
                .copyWith(
                  createdAt: existing?.createdAt ?? campaign.createdAt,
                  updatedAt: now,
                )
                .toCompanion(),
          );

      final existingNeedIds = (await (_db.select(_db.needs)
                ..where((n) => n.campaignId.equals(campaign.id)))
              .get())
          .map((n) => n.id)
          .toSet();

      for (final need in needs) {
        final n = need.copyWith(campaignId: campaign.id);
        if (existingNeedIds.contains(n.id)) {
          await (_db.update(_db.needs)..where((t) => t.id.equals(n.id)))
              .write(n.toEditableFieldsCompanion(now));
        } else {
          await _db.into(_db.needs).insert(
                n
                    .copyWith(
                      receivedQuantity: 0,
                      distributedQuantity: 0,
                      createdAt: now,
                      updatedAt: now,
                    )
                    .toInsertCompanion(),
              );
        }
      }

      // Besoins retirés du formulaire.
      final keptIds = needs.map((n) => n.id).toSet();
      for (final removedId in existingNeedIds.difference(keptIds)) {
        await _deleteOrDeactivateNeed(removedId, now);
      }
    });
  }

  Future<void> _deleteOrDeactivateNeed(String needId, DateTime now) async {
    if (await _needHasMovements(needId)) {
      await (_db.update(_db.needs)..where((t) => t.id.equals(needId))).write(
        NeedsCompanion(isActive: const Value(false), updatedAt: Value(now)),
      );
    } else {
      await (_db.delete(_db.needs)..where((t) => t.id.equals(needId))).go();
    }
  }

  Future<bool> _needHasMovements(String needId) async {
    final count = _db.needTransactions.id.count();
    final query = _db.selectOnly(_db.needTransactions)
      ..addColumns([count])
      ..where(_db.needTransactions.needId.equals(needId));
    return ((await query.getSingle()).read(count) ?? 0) > 0;
  }

  @override
  Future<void> applyAction(String id, CampaignAction action) {
    return _db.transaction(() async {
      final campaign = await getCampaign(id);
      if (campaign == null) {
        throw const DomainException('Campagne introuvable.');
      }
      if (!CampaignLifecycle.canApply(campaign.status, action)) {
        throw DomainException(
          'Action « ${action.label} » impossible pour une campagne '
          '${campaign.status.label.toLowerCase()}.',
        );
      }
      final now = _now();
      final reactivating = action.target == CampaignStatus.active;
      if (reactivating &&
          campaign.endDate != null &&
          campaign.endDate!.isBefore(now)) {
        throw const DomainException(
          'La date de fin est passée : modifiez d\'abord la période de la '
          'campagne avant de la réactiver.',
        );
      }
      await (_db.update(_db.campaigns)..where((c) => c.id.equals(id))).write(
        CampaignsCompanion(
          status: Value(action.target.dbValue),
          updatedAt: Value(now),
        ),
      );
    });
  }

  @override
  Future<String> duplicate(String id) {
    return _db.transaction(() async {
      final source = await getCampaign(id);
      if (source == null) {
        throw const DomainException('Campagne introuvable.');
      }
      final now = _now();
      final copyId = newId();
      final copy = source.copyWith(
        id: copyId,
        title: _copyTitle(source.title),
        status: CampaignStatus.draft,
        createdAt: now,
        updatedAt: now,
      );
      await _db.into(_db.campaigns).insert(copy.toCompanion());

      final needs = await (_db.select(_db.needs)
            ..where((n) => n.campaignId.equals(id) & n.isActive.equals(true)))
          .get();
      for (final n in needs) {
        await _db.into(_db.needs).insert(
              n
                  .toEntity()
                  .copyWith(
                    id: newId(),
                    campaignId: copyId,
                    receivedQuantity: 0,
                    distributedQuantity: 0,
                    createdAt: now,
                    updatedAt: now,
                  )
                  .toInsertCompanion(),
            );
      }
      return copyId;
    });
  }

  String _copyTitle(String title) {
    const suffix = ' (copie)';
    final base = title.length + suffix.length > 120
        ? title.substring(0, 120 - suffix.length)
        : title;
    return '$base$suffix';
  }

  @override
  Future<bool> canDelete(String id) async {
    final count = _db.needTransactions.id.count();
    final query = _db.selectOnly(_db.needTransactions).join([
      innerJoin(
        _db.needs,
        _db.needs.id.equalsExp(_db.needTransactions.needId),
        useColumns: false,
      ),
    ])
      ..addColumns([count])
      ..where(_db.needs.campaignId.equals(id));
    return ((await query.getSingle()).read(count) ?? 0) == 0;
  }

  @override
  Future<void> delete(String id) {
    return _db.transaction(() async {
      if (!await canDelete(id)) {
        throw const DomainException(
          'Cette campagne possède un historique de mouvements : elle ne peut '
          'pas être supprimée. Archivez-la pour conserver la traçabilité.',
        );
      }
      await (_db.delete(_db.favorites)..where((f) => f.campaignId.equals(id)))
          .go();
      await (_db.delete(_db.needs)..where((n) => n.campaignId.equals(id)))
          .go();
      await (_db.delete(_db.campaigns)..where((c) => c.id.equals(id))).go();
    });
  }

  @override
  Future<int> refreshAutomaticStatuses(DateTime now) {
    return _db.transaction(() async {
      final rows = await (_db.select(_db.campaigns)
            ..where(
              (c) => c.status.isIn([
                CampaignStatus.scheduled.dbValue,
                CampaignStatus.active.dbValue,
              ]),
            ))
          .get();
      var changed = 0;
      for (final row in rows) {
        final next = CampaignLifecycle.automaticTransition(row.toEntity(), now);
        if (next == null) continue;
        await (_db.update(_db.campaigns)..where((c) => c.id.equals(row.id)))
            .write(
          CampaignsCompanion(status: Value(next.dbValue), updatedAt: Value(now)),
        );
        changed++;
      }
      return changed;
    });
  }
}

/// Favoris en SQLite.
class DriftFavoriteRepository implements FavoriteRepository {
  DriftFavoriteRepository(this._db);

  final AppDatabase _db;

  @override
  Stream<Set<String>> watchFavoriteIds(String userId) {
    final query = _db.select(_db.favorites)
      ..where((f) => f.userId.equals(userId));
    return query.watch().map((rows) => rows.map((r) => r.campaignId).toSet());
  }

  @override
  Future<bool> toggle(String userId, String campaignId) {
    return _db.transaction(() async {
      final deleted = await (_db.delete(_db.favorites)
            ..where(
              (f) => f.userId.equals(userId) & f.campaignId.equals(campaignId),
            ))
          .go();
      if (deleted > 0) return false;
      await _db.into(_db.favorites).insert(
            FavoritesCompanion.insert(
              id: newId(),
              userId: userId,
              campaignId: campaignId,
              createdAt: DateTime.now(),
            ),
          );
      return true;
    });
  }
}
