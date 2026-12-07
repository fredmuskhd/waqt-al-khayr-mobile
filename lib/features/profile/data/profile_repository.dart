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
    final url = await _uploadUserImage(
      userId: userId,
      image: image,
      name: 'profile',
    );
    await _firestore.collection('users').doc(userId).update({'photoUrl': url});
    await _auth.currentUser!.updatePhotoURL(url);
  }

  Future<void> updateCoverPhoto({
    required String userId,
    required XFile image,
  }) async {
    _requireCurrentUser(userId);
    final url = await _uploadUserImage(
      userId: userId,
      image: image,
      name: 'cover',
    );
    await _firestore.collection('users').doc(userId).update({
      'coverPhotoUrl': url,
    });
  }

  Future<String> _uploadUserImage({
    required String userId,
    required XFile image,
    required String name,
  }) async {
    final extension = image.name.split('.').last.toLowerCase();
    final contentType = switch (extension) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      'heic' || 'heif' => 'image/heic',
      _ => 'image/jpeg',
    };
    final reference = _storage.ref('users/$userId/$name.$extension');
    final upload = reference.putData(
      await image.readAsBytes(),
      SettableMetadata(contentType: contentType),
    );
    final snapshot = await upload;
    try {
      return await snapshot.ref.getDownloadURL();
    } on FirebaseException catch (error) {
      throw FirebaseException(
        plugin: error.plugin,
        code: error.code,
        message:
            'Le fichier a été téléversé, mais son URL est introuvable '
            '(${reference.name}) : ${error.message}',
        stackTrace: error.stackTrace,
      );
    }
  }

  Future<PersonalActivityStats> loadActivity(String userId) async {
    _requireCurrentUser(userId);
    final snapshots = await Future.wait([
      _firestore
          .collection('commitments')
          .where('userId', isEqualTo: userId)
          .get(),
      _firestore
          .collection('attendance')
          .where('userId', isEqualTo: userId)
          .get(),
    ]);
    return PersonalActivityStats.fromRecords(
      commitments: snapshots[0].docs.map((document) => document.data()),
      attendanceRecords: snapshots[1].docs.map((document) => document.data()),
    );
  }

  void _requireCurrentUser(String userId) {
    if (_auth.currentUser?.uid != userId) {
      throw StateError('Cette opération est réservée au compte connecté.');
    }
  }
}

class PersonalActivityStats {
  factory PersonalActivityStats.fromRecords({
    required Iterable<Map<String, dynamic>> commitments,
    required Iterable<Map<String, dynamic>> attendanceRecords,
  }) {
    final records = commitments.toList(growable: false);
    final donations = records
        .where((record) => record['type'] == 'donation')
        .toList(growable: false);
    final missions = records
        .where((record) => record['type'] == 'volunteer')
        .toList(growable: false);
    final inactiveStatuses = {
      'completed',
      'cancelled',
      'canceled',
      'rejected',
      'fulfilled',
      'no_show',
    };
    final activeCommitments = records.where((record) {
      final status = record['status'];
      return status is! String ||
          !inactiveStatuses.contains(status.toLowerCase());
    }).length;
    final attended = attendanceRecords.where((record) {
      final status = record['status'];
      return status == 'checkedIn' || status == 'checkedOut';
    }).length;

    return PersonalActivityStats(
      donationCount: donations.length,
      commitmentCount: records.length,
      activeCommitmentCount: activeCommitments,
      missionCount: missions.length,
      attendanceCount: attended,
    );
  }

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
