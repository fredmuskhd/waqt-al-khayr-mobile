import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../auth/data/auth_providers.dart';

class ProfileRepository {
  ProfileRepository({
    required FirebaseFirestore firestore,
    required FirebaseAuth auth,
    required LocalProfileImageStore localImages,
  }) : _firestore = firestore,
       _auth = auth,
       _localImages = localImages;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final LocalProfileImageStore _localImages;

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
    await _localImages.save(
      userId: userId,
      kind: LocalProfileImageKind.profile,
      image: image,
    );
  }

  Future<String?> getLocalPhotoPath(String userId) {
    return _localImages.getPath(userId, LocalProfileImageKind.profile);
  }

  Future<void> updateCoverPhoto({
    required String userId,
    required XFile image,
  }) async {
    _requireCurrentUser(userId);
    await _localImages.save(
      userId: userId,
      kind: LocalProfileImageKind.cover,
      image: image,
    );
  }

  Future<String?> getLocalCoverPhotoPath(String userId) {
    return _localImages.getPath(userId, LocalProfileImageKind.cover);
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

enum LocalProfileImageKind { profile, cover }

class LocalProfileImageStore {
  LocalProfileImageStore({required Future<Directory> Function() getDirectory})
    : _getDirectory = getDirectory;

  final Future<Directory> Function() _getDirectory;

  Future<String?> getPath(String userId, LocalProfileImageKind kind) async {
    final preferences = await SharedPreferences.getInstance();
    final path = preferences.getString(_preferenceKey(userId, kind));
    if (path == null || await File(path).exists()) return path;
    await preferences.remove(_preferenceKey(userId, kind));
    return null;
  }

  Future<String> save({
    required String userId,
    required LocalProfileImageKind kind,
    required XFile image,
  }) async {
    final directory = await _getDirectory();
    final photoDirectory = Directory(
      '${directory.path}${Platform.pathSeparator}profile_images',
    );
    await photoDirectory.create(recursive: true);

    final extension = image.name.contains('.')
        ? image.name.split('.').last.toLowerCase()
        : 'jpg';
    final safeExtension =
        const {'jpg', 'jpeg', 'png', 'webp', 'heic', 'heif'}.contains(extension)
        ? extension
        : 'jpg';
    final path =
        '${photoDirectory.path}${Platform.pathSeparator}'
        '${userId}_${kind.name}.$safeExtension';
    await File(path).writeAsBytes(await image.readAsBytes(), flush: true);

    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(
      _preferenceKey(userId, kind),
      path,
    );
    if (!saved) {
      throw StateError('Le chemin de la photo n’a pas pu être enregistré.');
    }
    return path;
  }

  String _preferenceKey(String userId, LocalProfileImageKind kind) =>
      'local_${kind.name}_photo_$userId';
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
    localImages: LocalProfileImageStore(
      getDirectory: getApplicationDocumentsDirectory,
    ),
  );
});

final localProfilePhotoPathProvider = FutureProvider.family<String?, String>((
  ref,
  userId,
) {
  return ref.watch(profileRepositoryProvider).getLocalPhotoPath(userId);
});

final localProfileCoverPhotoPathProvider =
    FutureProvider.family<String?, String>((ref, userId) {
      return ref
          .watch(profileRepositoryProvider)
          .getLocalCoverPhotoPath(userId);
    });

final personalActivityProvider =
    FutureProvider.family<PersonalActivityStats, String>((ref, userId) {
      return ref.watch(profileRepositoryProvider).loadActivity(userId);
    });
