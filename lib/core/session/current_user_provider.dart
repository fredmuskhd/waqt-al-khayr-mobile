import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../features/auth/data/auth_providers.dart' show currentProfileProvider;
import '../../features/auth/domain/user_profile.dart' show UserRole;

/// Utilisateur connecté, tel que le module Campagnes en a besoin.
class SessionUser {
  const SessionUser({
    required this.id,
    required this.fullName,
    this.isAdmin = false,
  });

  final String id;
  final String fullName;
  final bool isAdmin;
}

final _authUserProvider = StreamProvider<User?>(
  (ref) => FirebaseAuth.instance.authStateChanges(),
);

/// Profil lu dans la collection users (document users/{uid}).
final _userDocProvider = StreamProvider.family<Map<String, dynamic>?, String>(
  (ref, uid) => FirebaseFirestore.instance
      .collection('users')
      .doc(uid)
      .snapshots()
      .map((doc) => doc.data()),
);

/// Utilisateur courant, construit à partir de Firebase Auth et du document
/// `users/{uid}`.
///
/// Le rôle administrateur vient de roles (liste contenant admin) dans le profil de session, avec role et isAdmin en secours.
/// Ce contrôle côté application ne remplace pas les règles de sécurité
/// Firestore, qui doivent aussi réserver l'écriture aux admins.
final currentUserProvider = Provider<SessionUser>((ref) {
  final user =
      ref.watch(_authUserProvider).value ?? FirebaseAuth.instance.currentUser;
  if (user == null) return const SessionUser(id: '', fullName: '');

  final data = ref.watch(_userDocProvider(user.uid)).value;
  final name =
      (data?['fullName'] ?? data?['name'] ?? user.displayName ?? user.email ?? '')
          as String;
  final profile = ref.watch(currentProfileProvider);
  final rolesField = data?['roles'];
  final isAdmin =
      profile?.roles.contains(UserRole.admin) == true ||
      (rolesField is List && rolesField.contains('admin')) ||
      data?['role'] == 'admin' ||
      data?['isAdmin'] == true;

  return SessionUser(id: user.uid, fullName: name, isAdmin: isAdmin);
});