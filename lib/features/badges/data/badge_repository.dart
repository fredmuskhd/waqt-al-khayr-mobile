import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/auth_providers.dart';
import '../domain/badge.dart';

class BadgeRepository {
  BadgeRepository(this._firestore);

  final FirebaseFirestore _firestore;

  static const definitions = [
    BadgeDefinition(
      id: 'first_step',
      title: 'Premier pas',
      description: 'Réalisez votre première action solidaire.',
      threshold: 1,
      actionLabel: 'action',
    ),
    BadgeDefinition(
      id: 'generous_heart',
      title: 'Cœur généreux',
      description: 'Contribuez cinq fois à une action ou campagne.',
      threshold: 5,
      actionLabel: 'actions',
    ),
    BadgeDefinition(
      id: 'committed',
      title: 'Engagement durable',
      description: 'Atteignez dix actions solidaires.',
      threshold: 10,
      actionLabel: 'actions',
    ),
    BadgeDefinition(
      id: 'hands_in_action',
      title: 'Mains en action',
      description: 'Participez à votre première mission bénévole.',
      threshold: 1,
      actionLabel: 'présence bénévole',
    ),
  ];

  Future<void> ensureDefaultDefinitions() async {
    final collection = _firestore.collection('badges');
    final existing = await collection.get();
    final existingIds = existing.docs.map((document) => document.id).toSet();
    final missing = definitions
        .where((definition) => !existingIds.contains(definition.id))
        .toList(growable: false);
    if (missing.isEmpty) return;
    final batch = _firestore.batch();
    for (final definition in missing) {
      batch.set(collection.doc(definition.id), {
        ...definition.toMap(),
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }

  Future<SolidarityPassport> loadPassport(
    String userId, {
    required bool isAdmin,
  }) async {
    if (isAdmin) await ensureDefaultDefinitions();

    final results = await Future.wait([
      _firestore
          .collection('donations')
          .where('userId', isEqualTo: userId)
          .get(),
      _firestore
          .collection('donations')
          .where('donorId', isEqualTo: userId)
          .get(),
      _firestore
          .collection('commitments')
          .where('userId', isEqualTo: userId)
          .get(),
      _firestore
          .collection('commitments')
          .where('donorId', isEqualTo: userId)
          .get(),
      _firestore
          .collection('attendance')
          .where('userId', isEqualTo: userId)
          .get(),
      _firestore
          .collection('attendance')
          .where('volunteerId', isEqualTo: userId)
          .get(),
      _firestore
          .collection('user_badges')
          .where('userId', isEqualTo: userId)
          .get(),
    ]);

    final donations = _uniqueById([...results[0].docs, ...results[1].docs]);
    final commitments = _uniqueById([
      ...results[2].docs,
      ...results[3].docs,
    ]).where((document) {
      return document.data()['type'] == 'donation' && _isCompleted(document);
    }).toList(growable: false);
    final attendance = _uniqueById([...results[4].docs, ...results[5].docs])
        .where(_isAttended)
        .toList(growable: false);
    final earnedDocs = {
      for (final document in results[6].docs)
        document.data()['badgeId'] as String? ?? document.id: document,
    };
    final totalActions =
        donations.length + commitments.length + attendance.length;
    final badgeProgress = <PassportProgress>[];
    for (final definition in definitions) {
      final progress = definition.id == 'hands_in_action'
          ? attendance.length
          : totalActions;
      final existing = earnedDocs[definition.id];
      final isEarned = progress >= definition.threshold || existing != null;
      final timestamp = existing?.data()['awardedAt'];
      badgeProgress.add(
        PassportProgress(
          definition: definition,
          progress: progress.clamp(0, definition.threshold).toInt(),
          isEarned: isEarned,
          earnedAt: timestamp is Timestamp ? timestamp.toDate() : null,
        ),
      );
    }

    return SolidarityPassport(
      totalActions: totalActions,
      totalPoints: totalActions * 10 + attendance.length * 5,
      badges: badgeProgress,
    );
  }

  bool _isCompleted(QueryDocumentSnapshot<Map<String, dynamic>> document) {
    final status = (document.data()['status'] as String? ?? '').toLowerCase();
    return const {
      'completed',
      'fulfilled',
      'received',
      'confirmed',
      'approved',
    }.contains(status);
  }

  bool _isAttended(QueryDocumentSnapshot<Map<String, dynamic>> document) {
    final status = document.data()['status'];
    return status == 'checkedIn' || status == 'checkedOut';
  }

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _uniqueById(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> documents,
  ) {
    return {
      for (final document in documents) document.id: document,
    }.values.toList(growable: false);
  }
}

final badgeRepositoryProvider = Provider<BadgeRepository>(
  (ref) => BadgeRepository(ref.watch(firestoreProvider)),
);

final solidarityPassportProvider =
    FutureProvider.family<SolidarityPassport, ({String userId, bool isAdmin})>((
      ref,
      params,
    ) {
      return ref
          .watch(badgeRepositoryProvider)
          .loadPassport(params.userId, isAdmin: params.isAdmin);
    });
