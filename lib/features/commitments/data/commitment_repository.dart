import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/contracts/commitment_summary_reader.dart';
import '../../../core/contracts/contract_providers.dart';
import '../../../core/contracts/notification_event_bus.dart';
import '../../attendance/domain/attendance.dart';
import '../../auth/data/auth_providers.dart';
import '../domain/commitment.dart';
import '../../donors/domain/need_availability.dart';

final commitmentRepositoryProvider = Provider<CommitmentRepository>((ref) {
  return CommitmentRepository(
    firestore: ref.watch(firestoreProvider),
    auth: ref.watch(firebaseAuthProvider),
    notificationEvents: ref.watch(notificationEventBusProvider),
  );
});

final myCommitmentsProvider = StreamProvider<List<Commitment>>((ref) {
  final user = ref.watch(firebaseAuthProvider).currentUser;
  if (user == null) return Stream.value(const []);
  return ref.watch(commitmentRepositoryProvider).watchForUser(user.uid);
});

final allCommitmentsProvider = StreamProvider<List<Commitment>>((ref) {
  return ref.watch(commitmentRepositoryProvider).watchAll();
});

final commitmentByIdProvider =
    StreamProvider.family<Commitment?, String>((ref, commitmentId) {
      return ref
          .watch(commitmentRepositoryProvider)
          .watchById(commitmentId);
    });

class CommitmentRepository implements CommitmentSummaryReader {
  CommitmentRepository({
    required FirebaseFirestore firestore,
    required FirebaseAuth auth,
    required NotificationEventBus notificationEvents,
  }) : _firestore = firestore,
       _auth = auth,
       _notificationEvents = notificationEvents;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final NotificationEventBus _notificationEvents;
  CollectionReference<Map<String, dynamic>> get _commitments =>
      _firestore.collection('commitments');

  Stream<List<Commitment>> watchForUser(String userId) {
    return _commitments
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map(_decode)
        .map(_newestFirst);
  }

  Stream<List<Commitment>> watchForCurrentUser() {
    final user = _auth.currentUser;
    if (user == null) return Stream.value(const []);
    return watchForUser(user.uid);
  }

  Stream<List<Commitment>> watchAll() {
    return _commitments.snapshots().map(_decode).map(_newestFirst);
  }

  Stream<List<Commitment>> watchForSlot(String slotId) {
    return _commitments
        .where('slotId', isEqualTo: slotId)
        .snapshots()
        .map(_decode)
        .map((items) {
          items.sort((a, b) => a.createdAt.compareTo(b.createdAt));
          return items;
        });
  }

  Stream<Commitment?> watchById(String commitmentId) {
    return _commitments.doc(commitmentId).snapshots().map(
      (snapshot) => snapshot.exists
          ? Commitment.fromMap(snapshot.id, snapshot.data()!)
          : null,
    );
  }

  Future<String> createDonation({
    required String campaignId,
    required String campaignTitle,
    required String needId,
    required String needTitle,
    required double quantity,
    required String unit,
  }) async {
    if (quantity <= 0 || !quantity.isFinite) {
      throw ArgumentError.value(
        quantity,
        'quantity',
        'La quantité doit être positive.',
      );
    }
    final user = _requireUser();
    final profile = await _firestore.collection('users').doc(user.uid).get();
    final userName = profile.data()?['displayName'];
    if (userName is! String || userName.trim().isEmpty) {
      throw StateError('Le profil utilisateur est incomplet.');
    }

    final reference = _commitments.doc();
    final needRef = _firestore.collection('needs').doc(needId);
    final campaignRef = _firestore.collection('campaigns').doc(campaignId);
    final balanceRef = _firestore
        .collection('need_pledge_balances')
        .doc(needId);
    final now = DateTime.now();
    final commitmentId = await _firestore.runTransaction((transaction) async {
      final needSnapshot = await transaction.get(needRef);
      final balanceSnapshot = await transaction.get(balanceRef);
      final campaignSnapshot = await transaction.get(campaignRef);
      if (!needSnapshot.exists) throw StateError('Ce besoin n’existe plus.');
      if (!campaignSnapshot.exists ||
          campaignSnapshot.data()?['isPublished'] != true) {
        throw StateError('Cette campagne n’est plus ouverte.');
      }
      final need = needSnapshot.data()!;
      if (need['isOpen'] != true || need['campaignId'] != campaignId) {
        throw StateError('Ce besoin n’accepte plus de promesses.');
      }

      final baseQuantity = NeedAvailability.baseQuantityFrom(need);
      final reservedQuantity = NeedAvailability.reservedQuantityFrom(
        balanceSnapshot.data(),
      );
      final availableQuantity = (baseQuantity - reservedQuantity).clamp(
        0,
        double.infinity,
      );
      if (quantity > availableQuantity) {
        throw StateError(
          'La quantité demandée dépasse les ${availableQuantity.toStringAsFixed(2)} $unit encore disponibles.',
        );
      }

      transaction.set(balanceRef, {
        'needId': needId,
        'reservedQuantity': reservedQuantity + quantity,
        'lastCommitmentId': reference.id,
        'updatedAt': now,
      }, SetOptions(merge: true));
      transaction.set(
        reference,
        Commitment(
          id: reference.id,
          userId: user.uid,
          userName: userName,
          type: CommitmentType.donation,
          status: CommitmentStatus.pending,
          campaignId: campaignId,
          campaignTitle:
              _displayName(campaignSnapshot.data()!) ?? campaignTitle,
          needId: needId,
          needTitle: _displayName(need) ?? needTitle,
          quantity: quantity,
          unit: unit,
          createdAt: now,
        ).toMap(),
      );
      return reference.id;
    });
    _publishNotification(
      NotificationEvent(
        type: NotificationEventType.commitmentCreated,
        userId: user.uid,
        campaignId: campaignId,
        referenceId: commitmentId,
      ),
    );
    return commitmentId;
  }

  Future<CommitmentStatus> reserveVolunteerSlot({
    required String slotId,
  }) async {
    final user = _requireUser();
    final profile = await _firestore.collection('users').doc(user.uid).get();
    final userName = profile.data()?['displayName'];
    if (userName is! String || userName.trim().isEmpty) {
      throw StateError('Le profil utilisateur est incomplet.');
    }

    final slotRef = _firestore.collection('volunteer_slots').doc(slotId);
    final commitmentId = base64Url
        .encode(utf8.encode('${user.uid}:$slotId'))
        .replaceAll('=', '');
    final commitmentRef = _commitments.doc(commitmentId);
    final now = DateTime.now();
    String? notificationCampaignId;
    DateTime? notificationStartAt;

    final status = await _firestore.runTransaction((transaction) async {
      final slotSnapshot = await transaction.get(slotRef);
      final existing = await transaction.get(commitmentRef);
      if (!slotSnapshot.exists) throw StateError('Ce créneau n’existe plus.');
      if (existing.exists) {
        throw StateError('Vous avez déjà réservé ce créneau.');
      }

      final slot = slotSnapshot.data()!;
      final capacity = _integer(slot['capacity'], 'capacity');
      final reserved = _integer(slot['reservedCount'] ?? 0, 'reservedCount');
      if (slot['isOpen'] != true) {
        throw StateError('Les inscriptions à ce créneau sont fermées.');
      }
      final slotTitle = slot['title'];
      final campaignId = slot['campaignId'];
      final campaignTitle = slot['campaignTitle'];
      final startsAt = _dateTime(slot['startsAt']);
      final endsAt = _dateTime(slot['endsAt']);
      final skills = slot['requiredSkills'];
      if (slotTitle is! String ||
          campaignId is! String ||
          campaignTitle is! String ||
          startsAt == null ||
          endsAt == null ||
          skills != null &&
              (skills is! List || skills.any((value) => value is! String))) {
        throw StateError('Les informations de cette mission sont invalides.');
      }
      notificationCampaignId = campaignId;
      notificationStartAt = startsAt;

      final status = CommitmentStatus.forVolunteerReservation(
        capacity: capacity,
        reservedCount: reserved,
      );
      final confirmed = status == CommitmentStatus.confirmed;
      final waitlist = List<String>.from(
        (slot['waitlistCommitmentIds'] as List?)?.whereType<String>() ??
            const <String>[],
      );
      final commitment = Commitment(
        id: commitmentId,
        userId: user.uid,
        userName: userName,
        type: CommitmentType.volunteer,
        status: status,
        campaignId: campaignId,
        campaignTitle: campaignTitle,
        slotId: slotId,
        slotTitle: slotTitle,
        slotStartsAt: startsAt,
        slotEndsAt: endsAt,
        locationName: slot['locationName'] as String?,
        requiredSkills: skills == null ? const [] : List<String>.from(skills),
        createdAt: now,
      );

      if (confirmed) {
        transaction.update(slotRef, {
          'reservedCount': reserved + 1,
          'lastCommitmentId': commitmentId,
          'updatedAt': now,
        });
      } else {
        waitlist.add(commitmentId);
        transaction.update(slotRef, {
          'waitlistCommitmentIds': waitlist,
          'lastCommitmentId': commitmentId,
          'updatedAt': now,
        });
      }
      transaction.set(commitmentRef, commitment.toMap());
      if (confirmed) {
        transaction.set(
          _firestore.collection('attendance').doc(commitmentId),
          _newAttendanceData(commitmentId, user.uid),
        );
      }
      return status;
    });
    _publishNotification(
      NotificationEvent(
        type: NotificationEventType.commitmentCreated,
        userId: user.uid,
        campaignId: notificationCampaignId,
        referenceId: commitmentId,
        scheduledAt: status == CommitmentStatus.confirmed
            ? notificationStartAt
            : null,
      ),
    );
    return status;
  }

  void _publishNotification(NotificationEvent event) {
    unawaited(
      _notificationEvents.publish(event).catchError((
        Object error,
        StackTrace stackTrace,
      ) {
        developer.log(
          'Unable to publish commitment notification.',
          name: 'waqt_al_khayr.commitments',
          error: error,
          stackTrace: stackTrace,
        );
      }),
    );
  }

  Future<void> cancel(String commitmentId) =>
      _cancel(commitmentId, adminOverride: false);

  Future<void> cancelAsAdmin(String commitmentId) async {
    return _cancel(commitmentId, adminOverride: true);
  }

  Future<void> rejectAsAdmin(String commitmentId) async {
    await _requireAdmin();
    final reference = _commitments.doc(commitmentId);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(reference);
      if (!snapshot.exists) throw StateError('Cet engagement est introuvable.');
      final current = Commitment.fromMap(commitmentId, snapshot.data()!);
      if (!current.status.canTransitionTo(CommitmentStatus.rejected)) {
        throw StateError(
          'Transition ${current.status.label} → Refusé impossible.',
        );
      }

      DocumentReference<Map<String, dynamic>>? slotRef;
      DocumentSnapshot<Map<String, dynamic>>? slotSnapshot;
      if (current.type == CommitmentType.volunteer &&
          current.status == CommitmentStatus.waitlisted &&
          current.slotId != null) {
        slotRef = _firestore
            .collection('volunteer_slots')
            .doc(current.slotId);
        slotSnapshot = await transaction.get(slotRef);
      }

      final now = DateTime.now();
      transaction.update(reference, {
        'status': CommitmentStatus.rejected.firestoreValue,
        'updatedAt': now,
      });
      if (slotSnapshot != null && slotSnapshot.exists && slotRef != null) {
        final slot = slotSnapshot.data()!;
        final queue = List<String>.from(
          (slot['waitlistCommitmentIds'] as List?)?.whereType<String>() ??
              const <String>[],
        )..remove(commitmentId);
        transaction.update(slotRef, {
          'waitlistCommitmentIds': queue,
          'updatedAt': now,
        });
      }
    });
  }

  Future<void> _cancel(
    String commitmentId, {
    required bool adminOverride,
  }) async {
    final user = _requireUser();
    if (adminOverride) await _requireAdmin();
    final commitmentRef = _commitments.doc(commitmentId);

    await _firestore.runTransaction((transaction) async {
      final commitmentSnapshot = await transaction.get(commitmentRef);
      if (!commitmentSnapshot.exists) {
        throw StateError('Cet engagement n’existe plus.');
      }
      final commitment = Commitment.fromMap(
        commitmentId,
        commitmentSnapshot.data()!,
      );
      if (!adminOverride && commitment.userId != user.uid) {
        throw StateError('Vous ne pouvez annuler que vos propres engagements.');
      }
      if (commitment.status != CommitmentStatus.pending &&
          commitment.status != CommitmentStatus.confirmed &&
          commitment.status != CommitmentStatus.waitlisted) {
        throw StateError('Cet engagement ne peut plus être annulé.');
      }

      DocumentSnapshot<Map<String, dynamic>>? slotSnapshot;
      DocumentReference<Map<String, dynamic>>? slotRef;
      DocumentSnapshot<Map<String, dynamic>>? attendanceSnapshot;
      DocumentReference<Map<String, dynamic>>? attendanceRef;
      DocumentSnapshot<Map<String, dynamic>>? pledgeBalanceSnapshot;
      DocumentReference<Map<String, dynamic>>? pledgeBalanceRef;
      final queuedSnapshots = <DocumentSnapshot<Map<String, dynamic>>>[];
      final staleQueueIds = <String>[];
      if (commitment.type == CommitmentType.volunteer &&
          commitment.slotId != null) {
        slotRef = _firestore
            .collection('volunteer_slots')
            .doc(commitment.slotId);
        slotSnapshot = await transaction.get(slotRef);
        if (slotSnapshot.exists &&
            commitment.status != CommitmentStatus.waitlisted) {
          final ids = List<String>.from(
            (slotSnapshot.data()!['waitlistCommitmentIds'] as List?)
                    ?.whereType<String>() ??
                const <String>[],
          );
          for (final id in ids) {
            final queued = await transaction.get(_commitments.doc(id));
            if (queued.exists &&
                queued.data()?['status'] ==
                    CommitmentStatus.waitlisted.firestoreValue) {
              if (queuedSnapshots.isEmpty) {
                queuedSnapshots.add(queued);
              }
            } else {
              staleQueueIds.add(id);
            }
          }
        }
      }
      if (commitment.type == CommitmentType.volunteer &&
          commitment.status == CommitmentStatus.confirmed) {
        attendanceRef = _firestore.collection('attendance').doc(commitmentId);
        attendanceSnapshot = await transaction.get(attendanceRef);
        final attendanceData = attendanceSnapshot.data();
        if (attendanceData != null &&
            Attendance.fromMap(commitmentId, attendanceData).status !=
                AttendanceStatus.expected) {
          throw StateError(
            'Une mission déjà pointée doit être clôturée par l’administration.',
          );
        }
      }
      if (commitment.type == CommitmentType.donation) {
        final needId = commitment.needId;
        final quantity = commitment.quantity;
        if (needId == null || quantity == null || quantity <= 0) {
          throw StateError('La promesse ne contient pas une quantité valide.');
        }
        pledgeBalanceRef = _firestore
            .collection('need_pledge_balances')
            .doc(needId);
        pledgeBalanceSnapshot = await transaction.get(pledgeBalanceRef);
        if (!pledgeBalanceSnapshot.exists) {
          throw StateError(
            'Le compteur des quantités promises est incohérent.',
          );
        }
        final reserved = NeedAvailability.reservedQuantityFrom(
          pledgeBalanceSnapshot.data(),
        );
        if (reserved < quantity) {
          throw StateError(
            'Le compteur des quantités promises est incohérent.',
          );
        }
      }

      final now = DateTime.now();
      transaction.update(commitmentRef, {
        'status': CommitmentStatus.cancelled.firestoreValue,
        'updatedAt': now,
      });
      if (attendanceSnapshot != null &&
          attendanceSnapshot.exists &&
          attendanceRef != null) {
        transaction.update(attendanceRef, {
          'status': AttendanceStatus.cancelled.name,
        });
      }
      if (pledgeBalanceSnapshot != null &&
          pledgeBalanceSnapshot.exists &&
          pledgeBalanceRef != null) {
        final balanceData = pledgeBalanceSnapshot.data()!;
        final reserved = (balanceData['reservedQuantity'] as num).toDouble();
        transaction.update(pledgeBalanceRef, {
          'reservedQuantity': reserved - commitment.quantity!,
          'lastCommitmentId': commitmentId,
          'updatedAt': now,
        });
      }

      if (slotSnapshot != null && slotSnapshot.exists && slotRef != null) {
        final slot = slotSnapshot.data()!;
        final queue =
            List<String>.from(
                (slot['waitlistCommitmentIds'] as List?)?.whereType<String>() ??
                    const <String>[],
              )
              ..remove(commitmentId)
              ..removeWhere(staleQueueIds.contains);
        final wasConfirmed = commitment.status == CommitmentStatus.confirmed;
        final reservedCount = _integer(
          slot['reservedCount'] ?? 0,
          'reservedCount',
        );
        if (wasConfirmed && reservedCount == 0) {
          throw StateError(
            'Le compteur de places est incohérent pour cette réservation.',
          );
        }
        if (wasConfirmed && queuedSnapshots.isNotEmpty) {
          final promoted = queuedSnapshots.single;
          queue.remove(promoted.id);
          transaction.update(promoted.reference, {
            'status': CommitmentStatus.confirmed.firestoreValue,
            'updatedAt': now,
          });
          transaction.update(slotRef, {
            'waitlistCommitmentIds': queue,
            'lastCommitmentId': promoted.id,
            'lastCancelledCommitmentId': commitmentId,
            'updatedAt': now,
          });
          transaction.set(
            _firestore.collection('attendance').doc(promoted.id),
            _newAttendanceData(
              promoted.id,
              promoted.data()!['userId'] as String,
            ),
          );
        } else {
          transaction.update(slotRef, {
            'reservedCount': wasConfirmed ? reservedCount - 1 : reservedCount,
            'lastCancelledCommitmentId': commitmentId,
            'waitlistCommitmentIds': queue,
            'updatedAt': now,
          });
        }
      }
    });
  }

  Future<void> updateStatus(
    String commitmentId,
    CommitmentStatus status,
  ) async {
    await _requireAdmin();

    final reference = _commitments.doc(commitmentId);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(reference);
      if (!snapshot.exists) throw StateError('Cet engagement est introuvable.');
      final current = Commitment.fromMap(commitmentId, snapshot.data()!);
      if (!current.status.canTransitionTo(status)) {
        throw StateError(
          'Transition ${current.status.label} → ${status.label} impossible.',
        );
      }
      DocumentReference<Map<String, dynamic>>? balanceRef;
      DocumentSnapshot<Map<String, dynamic>>? balanceSnapshot;
      if (current.type == CommitmentType.donation &&
          (status == CommitmentStatus.completed ||
              status == CommitmentStatus.cancelled ||
              status == CommitmentStatus.rejected)) {
        final needId = current.needId;
        final quantity = current.quantity;
        if (needId == null || quantity == null || quantity <= 0) {
          throw StateError('La promesse ne contient pas une quantité valide.');
        }
        balanceRef = _firestore
            .collection('need_pledge_balances')
            .doc(needId);
        balanceSnapshot = await transaction.get(balanceRef);
        if (!balanceSnapshot.exists) {
          throw StateError(
            'Le compteur des quantités promises est incohérent.',
          );
        }
        final reserved = NeedAvailability.reservedQuantityFrom(
          balanceSnapshot.data(),
        );
        if (reserved < quantity) {
          throw StateError(
            'Le compteur des quantités promises est incohérent.',
          );
        }
      }
      final now = DateTime.now();
      transaction.update(reference, {
        'status': status.firestoreValue,
        'updatedAt': now,
      });
      if (balanceSnapshot != null &&
          balanceSnapshot.exists &&
          balanceRef != null) {
        final balanceData = balanceSnapshot.data()!;
        transaction.update(balanceRef, {
          'reservedQuantity':
              (balanceData['reservedQuantity'] as num).toDouble() -
              current.quantity!,
          'lastCommitmentId': commitmentId,
          'updatedAt': now,
        });
      }
    });
  }

  @override
  Future<int> getCompletedCommitmentsCount(String userId) async {
    final result = await _commitments.where('userId', isEqualTo: userId).get();
    return result.docs
        .where(
          (document) =>
              document.data()['status'] ==
                  CommitmentStatus.completed.firestoreValue,
        )
        .length;
  }

  @override
  Future<int> getTotalVolunteerHours(String userId) async {
    final snapshots = await _firestore
        .collection('attendance')
        .where('userId', isEqualTo: userId)
        .get();
    final total = snapshots.docs.fold<double>(0, (totalHours, doc) {
      final data = doc.data();
      final hours = data['volunteerHours'];
      return totalHours +
          (data['status'] == 'checkedOut' && hours is num
              ? hours.toDouble()
              : 0);
    });
    return total.round();
  }

  @override
  Future<int> getActiveCommitmentsCount() async {
    final result = await _commitments
        .where(
          'status',
          whereIn: [
            CommitmentStatus.pending.firestoreValue,
            CommitmentStatus.confirmed.firestoreValue,
            CommitmentStatus.waitlisted.firestoreValue,
          ],
        )
        .count()
        .get();
    return result.count ?? 0;
  }

  User _requireUser() {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Connectez-vous pour continuer.');
    return user;
  }

  List<Commitment> _decode(QuerySnapshot<Map<String, dynamic>> snapshot) {
    return snapshot.docs
        .map((document) => Commitment.fromMap(document.id, document.data()))
        .toList();
  }

  List<Commitment> _newestFirst(List<Commitment> items) {
    items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return items;
  }

  int _integer(Object? value, String field) {
    if (value is int) return value;
    throw FormatException('Le champ $field doit être un nombre entier.');
  }

  DateTime? _dateTime(Object? value) {
    if (value is DateTime) return value;
    if (value is Timestamp) return value.toDate();
    return null;
  }

  String? _displayName(Map<String, dynamic> data) {
    final title = data['title'];
    if (title is String && title.trim().isNotEmpty) return title.trim();
    final name = data['name'];
    if (name is String && name.trim().isNotEmpty) return name.trim();
    return null;
  }

  Future<void> _requireAdmin() async {
    final user = _requireUser();
    final token = await user.getIdTokenResult();
    if (token.claims?['admin'] != true) {
      throw StateError('Cette action est réservée à l’administration.');
    }
  }

  Map<String, Object?> _newAttendanceData(String commitmentId, String userId) {
    return {
      'commitmentId': commitmentId,
      'userId': userId,
      'status': 'expected',
      'qrToken': _secureToken(),
      'createdAt': DateTime.now(),
    };
  }

  String _secureToken() {
    final random = Random.secure();
    return List.generate(
      32,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }
}
