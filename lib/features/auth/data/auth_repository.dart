import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../domain/user_profile.dart';

class AuthRepository {
  AuthRepository({
    required FirebaseAuth auth,
    required FirebaseFirestore firestore,
  }) : _auth = auth,
       _firestore = firestore;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  Stream<AuthSession> watchSession() {
    return _auth.idTokenChanges().asyncExpand((user) {
      if (user == null) return Stream.value(const AuthSession.signedOut());
      return watchProfile(user.uid).asyncMap((profile) async {
        final token = await user.getIdTokenResult();
        return AuthSession.authenticated(
          user,
          profile,
          hasAdminClaim: token.claims?['admin'] == true,
        );
      });
    });
  }

  Future<void> signIn({required String email, required String password}) async {
    await _auth.signInWithEmailAndPassword(
      email: email.trim().toLowerCase(),
      password: password,
    );
  }

  Future<void> register({
    required String displayName,
    required String email,
    required String phoneNumber,
    required String password,
    required Set<UserRole> roles,
  }) async {
    if (roles.isEmpty || roles.contains(UserRole.admin)) {
      throw ArgumentError.value(
        roles,
        'roles',
        'Inscription requires a user role.',
      );
    }

    final normalizedEmail = email.trim().toLowerCase();
    final credential = await _auth.createUserWithEmailAndPassword(
      email: normalizedEmail,
      password: password,
    );
    final user = credential.user;
    if (user == null) {
      throw StateError(
        'Firebase Authentication n’a retourné aucun utilisateur.',
      );
    }

    try {
      await _firestore
          .collection('users')
          .doc(user.uid)
          .set(
            UserProfile(
              uid: user.uid,
              displayName: displayName.trim(),
              email: normalizedEmail,
              phoneNumber: phoneNumber.trim(),
              roles: roles,
            ).toMap(),
          );
    } on FirebaseException {
      try {
        await user.delete();
      } on FirebaseAuthException catch (cleanupError) {
        throw FirebaseException(
          plugin: 'firebase_auth',
          code: 'profile-save-failed',
          message:
              'Le profil n’a pas pu être enregistré et le compte temporaire '
              'n’a pas pu être supprimé (${cleanupError.code}).',
        );
      }
      rethrow;
    }
  }

  Stream<UserProfile?> watchProfile(String uid) {
    return _firestore.collection('users').doc(uid).snapshots().map((snapshot) {
      final data = snapshot.data();
      return data == null ? null : UserProfile.fromMap(uid, data);
    });
  }

  Future<void> sendPasswordResetEmail(String email) async {
    await _auth.sendPasswordResetEmail(email: email.trim().toLowerCase());
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _auth.currentUser;
    final email = user?.email;
    if (user == null || email == null) {
      throw StateError('Aucun compte e-mail n’est connecté.');
    }

    final credential = EmailAuthProvider.credential(
      email: email,
      password: currentPassword,
    );
    await user.reauthenticateWithCredential(credential);
    await user.updatePassword(newPassword);
  }

  Future<void> signOut() => _auth.signOut();
}

class AuthSession {
  const AuthSession.signedOut()
    : user = null,
      profile = null,
      hasAdminClaim = false;

  const AuthSession.authenticated(
    this.user,
    this.profile, {
    this.hasAdminClaim = false,
  });

  final User? user;
  final UserProfile? profile;
  final bool hasAdminClaim;
}
