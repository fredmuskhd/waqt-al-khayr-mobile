import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/auth_providers.dart';
import '../domain/user_preferences.dart';

class UserPreferencesRepository {
  UserPreferencesRepository(this._firestore);

  final FirebaseFirestore _firestore;

  Stream<UserPreferences> watch(String userId) {
    return _firestore
        .collection('user_preferences')
        .doc(userId)
        .snapshots()
        .map((snapshot) => UserPreferences.fromMap(snapshot.data()));
  }

  Future<void> save(String userId, UserPreferences preferences) {
    return _firestore.collection('user_preferences').doc(userId).set({
      ...preferences.toMap(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }
}

final userPreferencesRepositoryProvider = Provider<UserPreferencesRepository>(
  (ref) => UserPreferencesRepository(ref.watch(firestoreProvider)),
);

final userPreferencesProvider = StreamProvider.family<UserPreferences, String>((
  ref,
  userId,
) {
  return ref.watch(userPreferencesRepositoryProvider).watch(userId);
});
