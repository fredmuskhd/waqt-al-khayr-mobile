
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/auth_providers.dart';
import '../domain/beneficiary.dart';

class BeneficiaryRepository {
  BeneficiaryRepository({
    required FirebaseFirestore firestore,
    required FirebaseAuth auth,
  }) : _firestore = firestore,
       _auth = auth;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _beneficiaries =>
      _firestore.collection('beneficiaries');

  Stream<List<Beneficiary>> watchAll() {
    return _beneficiaries.snapshots().map((snapshot) {
      final items = snapshot.docs
          .map((document) => Beneficiary.fromMap(document.id, document.data()))
          .toList()
        ..sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
      return List<Beneficiary>.unmodifiable(items);
    });
  }

  Stream<List<Beneficiary>> watchActive() {
    return watchAll().map(
      (items) => List<Beneficiary>.unmodifiable(
        items.where((beneficiary) => beneficiary.isActive),
      ),
    );
  }

  Future<void> save(Beneficiary beneficiary) async {
    await _requireAdmin();
    if (beneficiary.name.trim().isEmpty ||
        beneficiary.householdSize < 1 ||
        beneficiary.householdSize > 50 ||
        beneficiary.kind == BeneficiaryKind.person &&
            beneficiary.householdSize != 1) {
      throw ArgumentError('Vérifiez les informations du bénéficiaire.');
    }
    final now = FieldValue.serverTimestamp();
    final data = beneficiary.toMap();
    if (beneficiary.id.isEmpty) {
      await _beneficiaries.add({
        ...data,
        'createdAt': now,
        'updatedAt': now,
      });
    } else {
      await _beneficiaries.doc(beneficiary.id).update({
        ...data,
        'updatedAt': now,
      });
    }
  }

  Future<void> setActive(String id, {required bool active}) async {
    await _requireAdmin();
    await _beneficiaries.doc(id).update({
      'isActive': active,
      'updatedAt': FieldValue.serverTimestamp(),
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

final beneficiaryRepositoryProvider = Provider<BeneficiaryRepository>((ref) {
  return BeneficiaryRepository(
    firestore: ref.watch(firestoreProvider),
    auth: ref.watch(firebaseAuthProvider),
  );
});

final beneficiariesProvider = StreamProvider<List<Beneficiary>>((ref) {
  return ref.watch(beneficiaryRepositoryProvider).watchAll();
});

final activeBeneficiariesProvider = StreamProvider<List<Beneficiary>>((ref) {
  return ref.watch(beneficiaryRepositoryProvider).watchActive();
});
