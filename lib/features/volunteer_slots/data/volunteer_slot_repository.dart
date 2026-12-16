import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/auth_providers.dart';
import '../domain/volunteer_slot.dart';

final volunteerSlotRepositoryProvider = Provider<VolunteerSlotRepository>((
  ref,
) {
  return VolunteerSlotRepository(
    firestore: ref.watch(firestoreProvider),
    auth: ref.watch(firebaseAuthProvider),
  );
});

final openVolunteerSlotsProvider = StreamProvider<List<VolunteerSlot>>((ref) {
  return ref.watch(volunteerSlotRepositoryProvider).watchOpenSlots();
});

final openVolunteerSlotsForCampaignProvider =
    StreamProvider.family<List<VolunteerSlot>, String>((ref, campaignId) {
      return ref
          .watch(volunteerSlotRepositoryProvider)
          .watchOpenSlots(campaignId: campaignId);
    });

class VolunteerSlotRepository {
  VolunteerSlotRepository({
    required FirebaseFirestore firestore,
    required FirebaseAuth auth,
  }) : _firestore = firestore,
       _auth = auth;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  Stream<List<VolunteerSlot>> watchOpenSlots({String? campaignId}) {
    return _firestore
        .collection('volunteer_slots')
        .where('isOpen', isEqualTo: true)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs
                  .map((doc) => VolunteerSlot.fromMap(doc.id, doc.data()))
                  .where(
                    (slot) =>
                        slot.endsAt.isAfter(DateTime.now()) &&
                        (campaignId == null || slot.campaignId == campaignId),
                  )
                  .toList()
                ..sort((a, b) => a.startsAt.compareTo(b.startsAt)),
        );
  }

  Stream<List<VolunteerSlot>> watchAll() {
    return _firestore
        .collection('volunteer_slots')
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs
                  .map((doc) => VolunteerSlot.fromMap(doc.id, doc.data()))
                  .toList()
                ..sort((a, b) => a.startsAt.compareTo(b.startsAt)),
        );
  }

  Stream<VolunteerSlot?> watchById(String slotId) {
    return _firestore
        .collection('volunteer_slots')
        .doc(slotId)
        .snapshots()
        .map(
          (snapshot) => snapshot.exists
              ? VolunteerSlot.fromMap(snapshot.id, snapshot.data()!)
              : null,
        );
  }

  Future<String> create(VolunteerSlot slot) async {
    await _requireAdmin();
    final ref = _firestore.collection('volunteer_slots').doc();
    await ref.set(slot.toMap());
    return ref.id;
  }

  Future<void> update({
    required String slotId,
    required String title,
    required DateTime startsAt,
    required DateTime endsAt,
    required int capacity,
    required String locationName,
    required String description,
    required List<String> requiredSkills,
    required bool isOpen,
  }) async {
    await _requireAdmin();
    if (capacity < 1 || !endsAt.isAfter(startsAt)) {
      throw ArgumentError('Vérifiez la capacité et les horaires du créneau.');
    }
    final ref = _firestore.collection('volunteer_slots').doc(slotId);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(ref);
      if (!snapshot.exists) throw StateError('Ce créneau n’existe plus.');
      final reserved = snapshot.data()?['reservedCount'];
      if (reserved is! int || capacity < reserved) {
        throw StateError(
          'La capacité ne peut pas être inférieure aux réservations existantes.',
        );
      }
      transaction.update(ref, {
        'title': title.trim(),
        'startsAt': startsAt,
        'endsAt': endsAt,
        'capacity': capacity,
        'locationName': locationName.trim(),
        'description': description.trim(),
        'requiredSkills': requiredSkills,
        'isOpen': isOpen,
        'updatedAt': DateTime.now(),
      });
    });
  }

  Future<void> delete(String slotId) async {
    await _requireAdmin();
    final existingCommitments = await _firestore
        .collection('commitments')
        .where('slotId', isEqualTo: slotId)
        .limit(1)
        .get();
    if (existingCommitments.docs.isNotEmpty) {
      throw StateError(
        'Ce créneau possède un historique. Fermez-le pour le retirer des inscriptions.',
      );
    }

    final ref = _firestore.collection('volunteer_slots').doc(slotId);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(ref);
      if (!snapshot.exists) return;
      final slot = snapshot.data()!;
      final reserved = slot['reservedCount'];
      final waitlist = slot['waitlistCommitmentIds'];
      if (reserved != 0 ||
          (waitlist is List && waitlist.isNotEmpty) ||
          slot['lastCommitmentId'] != null ||
          slot['lastCancelledCommitmentId'] != null) {
        throw StateError(
          'Ce créneau possède un historique. Fermez-le pour le retirer des inscriptions.',
        );
      }
      transaction.delete(ref);
    });
  }

  Future<void> close(String slotId) async {
    await _requireAdmin();
    await _firestore.collection('volunteer_slots').doc(slotId).update({
      'isOpen': false,
      'updatedAt': DateTime.now(),
    });
  }

  Future<void> _requireAdmin() async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Connectez-vous pour continuer.');
    final token = await user.getIdTokenResult();
    if (token.claims?['admin'] != true) {
      throw StateError('Cette action est réservée à l’administration.');
    }
  }
}
