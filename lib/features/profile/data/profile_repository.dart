import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../auth/data/auth_providers.dart';

class ProfileRepository {
  ProfileRepository({
    required FirebaseFirestore firestore,
    required FirebaseAuth auth,
    required FirebaseStorage storage,
  }) : _firestore = firestore,
       _auth = auth,
       _storage = storage;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final FirebaseStorage _storage;

  Future<void> updateDetails({
    required String userId,
    required String displayName,
    required String phoneNumber,
  }) async {
    _requireCurrentUser(userId);
    final name = displayName.trim();
    if (name.isEmpty) throw ArgumentError.value(displayName, 'displayName');
    await _firestore.collection('users').doc(userId).update({
      'displayName': name,
      'phoneNumber': phoneNumber.trim(),
    });
    await _auth.currentUser!.updateDisplayName(name);
  }

  Future<void> updatePhoto({
    required String userId,
    required XFile image,
  }) async {
    _requireCurrentUser(userId);
    final extension = image.name.split('.').last.toLowerCase();
    final contentType = switch (extension) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      'heic' || 'heif' => 'image/heic',
      _ => 'image/jpeg',
    };
    final reference = _storage.ref('users/$userId/profile.$extension');
    final task = await reference.putData(
      await image.readAsBytes(),
      SettableMetadata(contentType: contentType),
    );
    final url = await task.ref.getDownloadURL();
    await _firestore.collection('users').doc(userId).update({'photoUrl': url});
    await _auth.currentUser!.updatePhotoURL(url);
  }

  Future<PersonalActivityStats> loadActivity(String userId) async {
    _requireCurrentUser(userId);
    final queries = await Future.wait([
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
          .collection('volunteer_slots')
          .where('userId', isEqualTo: userId)
          .get(),
      _firestore
          .collection('volunteer_slots')
          .where('volunteerId', isEqualTo: userId)
          .get(),
      _firestore
          .collection('attendance')
          .where('userId', isEqualTo: userId)
          .get(),
      _firestore
          .collection('attendance')
          .where('volunteerId', isEqualTo: userId)
          .get(),
    ]);
    final donations = _uniqueById([...queries[0].docs, ...queries[1].docs]);
    final commitments = _uniqueById([...queries[2].docs, ...queries[3].docs]);
    final donationCommitments = commitments
        .where((document) => document.data()['type'] == 'donation')
        .toList(growable: false);
    final missions = commitments
        .where((document) => document.data()['type'] == 'volunteer')
        .toList(growable: false);
    final attended = _uniqueById([...queries[6].docs, ...queries[7].docs])
        .where((document) {
          final status = document.data()['status'];
          return status == 'checkedIn' || status == 'checkedOut';
        })
        .toList(growable: false);
    final activeCommitments = commitments.where((document) {
      final status = (document.data()['status'] as String? ?? '').toLowerCase();
      return !const {
        'completed',
        'cancelled',
        'canceled',
        'rejected',
        'fulfilled',
      }.contains(status);
    }).length;
    return PersonalActivityStats(
      donationCount: donations.length + donationCommitments.length,
      commitmentCount: commitments.length,
      activeCommitmentCount: activeCommitments,
      missionCount: missions.length,
      attendanceCount: attended.length,
    );
  }

  void _requireCurrentUser(String userId) {
    if (_auth.currentUser?.uid != userId) {
      throw StateError('Cette opération est réservée au compte connecté.');
    }
  }

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _uniqueById(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> documents,
  ) {
    return {
      for (final document in documents) document.id: document,
    }.values.toList(growable: false);
  }
}

class PersonalActivityStats {
  const PersonalActivityStats({
    required this.donationCount,
    required this.commitmentCount,
    required this.activeCommitmentCount,
    required this.missionCount,
    required this.attendanceCount,
  });

  final int donationCount;
  final int commitmentCount;
  final int activeCommitmentCount;
  final int missionCount;
  final int attendanceCount;
}

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepository(
    firestore: ref.watch(firestoreProvider),
    auth: ref.watch(firebaseAuthProvider),
    storage: ref.watch(firebaseStorageProvider),
  );
});

final personalActivityProvider =
    FutureProvider.family<PersonalActivityStats, String>((ref, userId) {
      return ref.watch(profileRepositoryProvider).loadActivity(userId);
    });
