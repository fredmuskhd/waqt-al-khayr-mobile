import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/errors/domain_exception.dart';
import '../../../../core/utils/id_generator.dart';
import '../../../../core/utils/stream_combine.dart';
import '../../../needs/data/need_firestore_mappers.dart';
import '../../../needs/domain/entities/need.dart';
import '../../domain/entities/campaign.dart';
import '../../domain/entities/campaign_category.dart';
import '../../domain/entities/campaign_overview.dart';
import '../../domain/repositories/campaign_repository.dart';
import '../../domain/services/campaign_lifecycle.dart';
import '../mappers/campaign_firestore_mappers.dart';

/// Implémentation Firestore du [CampaignRepository].
///
/// Collections utilisées :
/// - `campaigns/{id}`
/// - `categories/{id}`
/// - `needs/{id}`            (champ `campaignId`)
/// - `need_transactions/{id}` (champs `needId` et `campaignId`)
/// - `favorites/{userId}_{campaignId}`
///
/// Tous les tris et filtres multiples sont faits côté Dart : ainsi aucun index
/// composite Firestore n'est nécessaire.
class FirestoreCampaignRepository implements CampaignRepository {
  FirestoreCampaignRepository(this._db, {DateTime Function()? clock})
    : _now = clock ?? DateTime.now;

  final FirebaseFirestore _db;
  final DateTime Function() _now;

  CollectionReference<Map<String, dynamic>> get _campaigns =>
      _db.collection('campaigns');
  CollectionReference<Map<String, dynamic>> get _categories =>
      _db.collection('categories');
  CollectionReference<Map<String, dynamic>> get _needs =>
      _db.collection('needs');
  CollectionReference<Map<String, dynamic>> get _transactions =>
      _db.collection('need_transactions');
  CollectionReference<Map<String, dynamic>> get _favorites =>
      _db.collection('favorites');

  // ---------------------------------------------------------------------------
  // Lecture
  // ---------------------------------------------------------------------------

  Stream<Map<String, CampaignCategory>> _categoriesById() => _categories
      .snapshots()
      .map((s) => {for (final d in s.docs) d.id: categoryFromDoc(d)});

  static int _byCreation(Need a, Need b) {
    final c = a.createdAt.compareTo(b.createdAt);
    return c != 0 ? c : a.id.compareTo(b.id);
  }

  static List<Need> _needsOf(Map<String, List<Need>> byCampaign, String id) {
    final list = <Need>[...?byCampaign[id]];
    list.sort(_byCreation);
    return List<Need>.unmodifiable(list);
  }

  List<CampaignOverview> _group(
    List<Campaign> campaigns,
    Map<String, CampaignCategory> categories,
    List<Need> activeNeeds,
  ) {
    final needsByCampaign = <String, List<Need>>{};
    for (final n in activeNeeds) {
      (needsByCampaign[n.campaignId] ??= <Need>[]).add(n);
    }
    final sorted = [...campaigns]
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

    return [
      for (final c in sorted)
        CampaignOverview(
          campaign: c,
          category: c.categoryId == null
              ? null
              : categories[c.categoryId] ??
                    (c.customCategoryName == null
                        ? null
                        : CampaignCategory(
                            id: c.categoryId!,
                            name: c.customCategoryName!,
                            iconName: 'heart',
                          )),
          needs: _needsOf(needsByCampaign, c.id),
        ),
    ];
  }
  /// Statut « vivant » : calculé à partir des dates, sans rien écrire dans
  /// Firestore (un donateur n'a pas le droit d'écrire).
  Campaign _withLiveStatus(Campaign c) {
    final next = CampaignLifecycle.automaticTransition(c, _now());
    return next == null ? c : c.copyWith(status: next);
  }
  /// Observe 3 collections et recalcule la liste à chaque modification :
  /// les barres de progression se mettent à jour automatiquement.
  @override
  Stream<List<CampaignOverview>> watchCampaigns({
    Set<CampaignStatus>? statuses,
  }) {
    final campaigns = _campaigns.snapshots().map(
            (s) => s.docs
          .map((d) => _withLiveStatus(campaignFromDoc(d)))
          .toList(growable: false),
    );
    final activeNeeds = _needs
        .where('isActive', isEqualTo: true)
        .snapshots()
        .map((s) => s.docs.map(needFromDoc).toList(growable: false));

    return combineLatest3(campaigns, _categoriesById(), activeNeeds, (
      List<Campaign> c,
      Map<String, CampaignCategory> cat,
      List<Need> n,
    ) {
      final filtered = statuses == null
          ? c
          : c.where((x) => statuses.contains(x.status)).toList();
      return _group(filtered, cat, n);
    });
  }

  @override
  Stream<CampaignOverview?> watchCampaign(String id) {
    final campaign = _campaigns.doc(id).snapshots();
    final activeNeeds = _needs
        .where('campaignId', isEqualTo: id)
        .where('isActive', isEqualTo: true)
        .snapshots()
        .map((s) => s.docs.map(needFromDoc).toList(growable: false));

    return combineLatest3(campaign, _categoriesById(), activeNeeds, (
      DocumentSnapshot<Map<String, dynamic>> doc,
      Map<String, CampaignCategory> cat,
      List<Need> n,
    ) {
      if (!doc.exists) return null;
            final list = _group([_withLiveStatus(campaignFromDoc(doc))], cat, n);
      return list.isEmpty ? null : list.first;
    });
  }

  @override
  Future<Campaign?> getCampaign(String id) async {
    final doc = await _campaigns.doc(id).get();
    return doc.exists ? campaignFromDoc(doc) : null;
  }

  @override
  Stream<List<CampaignCategory>> watchCategories() {
    return _categories.snapshots().map((s) {
      final docs = s.docs.where((d) => d.data()['isActive'] != false).toList()
        ..sort((a, b) {
          final pa = (a.data()['position'] as num?)?.toInt() ?? 0;
          final pb = (b.data()['position'] as num?)?.toInt() ?? 0;
          return pa.compareTo(pb);
        });
      return docs.map(categoryFromDoc).toList(growable: false);
    });
  }

  // ---------------------------------------------------------------------------
  // Écriture
  // ---------------------------------------------------------------------------

  Future<bool> _needHasMovements(String needId) async {
    final snap = await _transactions
        .where('needId', isEqualTo: needId)
        .limit(1)
        .get();
    return snap.docs.isNotEmpty;
  }

  /// Campagne + besoins écrits dans un seul `WriteBatch` (tout ou rien).
  @override
  Future<void> saveCampaign(Campaign campaign, List<Need> needs) async {
    final now = _now();
    final campaignRef = _campaigns.doc(campaign.id);

    final existing = await campaignRef.get();
    final createdAt = existing.exists
        ? campaignFromDoc(existing).createdAt
        : campaign.createdAt;

    final existingNeedDocs = await _needs
        .where('campaignId', isEqualTo: campaign.id)
        .get();
    final existingIds = existingNeedDocs.docs.map((d) => d.id).toSet();

    // Besoins retirés du formulaire : supprimés, ou désactivés s'ils ont un
    // historique de mouvements.
    final keptIds = needs.map((n) => n.id).toSet();
    final removedIds = existingIds.difference(keptIds);
    final withMovements = <String>{};
    for (final id in removedIds) {
      if (await _needHasMovements(id)) withMovements.add(id);
    }

    final batch = _db.batch();
    batch.set(
      campaignRef,
      campaignToMap(campaign.copyWith(createdAt: createdAt, updatedAt: now)),
    );

    for (final need in needs) {
      final n = need.copyWith(
        id: need.id.isEmpty ? newId() : need.id,
        campaignId: campaign.id,
      );
      final ref = _needs.doc(n.id);
      if (existingIds.contains(n.id)) {
        batch.update(ref, needEditableFields(n, now));
      } else {
        batch.set(
          ref,
          needToMap(
            n.copyWith(
              receivedQuantity: 0,
              distributedQuantity: 0,
              createdAt: now,
              updatedAt: now,
            ),
          ),
        );
      }
    }

    for (final id in removedIds) {
      final ref = _needs.doc(id);
      if (withMovements.contains(id)) {
        batch.update(ref, {
          'isActive': false,
          'updatedAt': Timestamp.fromDate(now),
        });
      } else {
        batch.delete(ref);
      }
    }

    await batch.commit();
  }

  @override
  Future<void> applyAction(String id, CampaignAction action) {
    return _db.runTransaction<void>((tx) async {
      final ref = _campaigns.doc(id);
      final snap = await tx.get(ref);
      if (!snap.exists) {
        throw const DomainException('Campagne introuvable.');
      }
      final campaign = campaignFromDoc(snap);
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
      tx.update(ref, {
        'status': action.target.dbValue,
        'updatedAt': Timestamp.fromDate(now),
      });
    });
  }

  @override
  Future<String> duplicate(String id) async {
    final sourceSnap = await _campaigns.doc(id).get();
    if (!sourceSnap.exists) {
      throw const DomainException('Campagne introuvable.');
    }
    final source = campaignFromDoc(sourceSnap);
    final now = _now();
    final copyId = newId();
    final copy = source.copyWith(
      id: copyId,
      title: _copyTitle(source.title),
      status: CampaignStatus.draft,
      createdAt: now,
      updatedAt: now,
    );

    final activeNeeds = await _needs
        .where('campaignId', isEqualTo: id)
        .where('isActive', isEqualTo: true)
        .get();

    final batch = _db.batch()..set(_campaigns.doc(copyId), campaignToMap(copy));
    for (final doc in activeNeeds.docs) {
      final n = needFromDoc(doc).copyWith(
        id: newId(),
        campaignId: copyId,
        receivedQuantity: 0,
        distributedQuantity: 0,
        createdAt: now,
        updatedAt: now,
      );
      batch.set(_needs.doc(n.id), needToMap(n));
    }
    await batch.commit();
    return copyId;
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
    final snap = await _transactions
        .where('campaignId', isEqualTo: id)
        .limit(1)
        .get();
    return snap.docs.isEmpty;
  }

  @override
  Future<void> delete(String id) async {
    if (!await canDelete(id)) {
      throw const DomainException(
        'Cette campagne possède un historique de mouvements : elle ne peut '
        'pas être supprimée. Archivez-la pour conserver la traçabilité.',
      );
    }
    final needs = await _needs.where('campaignId', isEqualTo: id).get();
    final favorites = await _favorites.where('campaignId', isEqualTo: id).get();

    final batch = _db.batch();
    for (final d in favorites.docs) {
      batch.delete(d.reference);
    }
    for (final d in needs.docs) {
      batch.delete(d.reference);
    }
    batch.delete(_campaigns.doc(id));
    await batch.commit();
  }

  @override
  Future<int> refreshAutomaticStatuses(DateTime now) async {
    final snap = await _campaigns
        .where(
          'status',
          whereIn: [
            CampaignStatus.scheduled.dbValue,
            CampaignStatus.active.dbValue,
          ],
        )
        .get();

    final batch = _db.batch();
    var changed = 0;
    for (final doc in snap.docs) {
      final next = CampaignLifecycle.automaticTransition(
        campaignFromDoc(doc),
        now,
      );
      if (next == null) continue;
      batch.update(doc.reference, {
        'status': next.dbValue,
        'updatedAt': Timestamp.fromDate(now),
      });
      changed++;
    }
    if (changed > 0) await batch.commit();
    return changed;
  }
}

/// Favoris dans Firestore : un document `favorites/{userId}_{campaignId}`.
class FirestoreFavoriteRepository implements FavoriteRepository {
  FirestoreFavoriteRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _favorites =>
      _db.collection('favorites');

  @override
  Stream<Set<String>> watchFavoriteIds(String userId) {
    return _favorites
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map(
          (s) => s.docs.map((d) => d.data()['campaignId'] as String).toSet(),
        );
  }

  @override
  Future<bool> toggle(String userId, String campaignId) {
    final ref = _favorites.doc('${userId}_$campaignId');
    return _db.runTransaction<bool>((tx) async {
      final snap = await tx.get(ref);
      if (snap.exists) {
        tx.delete(ref);
        return false;
      }
      tx.set(ref, {
        'userId': userId,
        'campaignId': campaignId,
        'createdAt': Timestamp.fromDate(DateTime.now()),
      });
      return true;
    });
  }
}
