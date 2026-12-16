import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/auth_providers.dart';
import '../domain/managed_user.dart';

class UserManagementRepository {
  const UserManagementRepository(this._firestore);

  final FirebaseFirestore _firestore;

  Stream<List<ManagedUser>> watchUsers() {
    return _firestore.collection('users').snapshots().map((snapshot) {
      final users = snapshot.docs
          .map((document) => ManagedUser.fromMap(document.id, document.data()))
          .toList()
        ..sort(
          (a, b) => a.displayName.toLowerCase().compareTo(
            b.displayName.toLowerCase(),
          ),
        );
      return List<ManagedUser>.unmodifiable(users);
    });
  }
}

final userManagementRepositoryProvider = Provider<UserManagementRepository>((
  ref,
) {
  return UserManagementRepository(ref.watch(firestoreProvider));
});

final managedUsersProvider = StreamProvider<List<ManagedUser>>((ref) {
  return ref.watch(userManagementRepositoryProvider).watchUsers();
});
