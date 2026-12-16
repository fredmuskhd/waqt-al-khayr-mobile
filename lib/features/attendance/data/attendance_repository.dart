import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/auth_providers.dart';
import '../../commitments/domain/commitment.dart';
import '../domain/attendance.dart';

final attendanceRepositoryProvider = Provider<AttendanceRepository>((ref) {
  return AttendanceRepository(
    firestore: ref.watch(firestoreProvider),
    auth: ref.watch(firebaseAuthProvider),
  );
});

final attendanceForCommitmentProvider =
    StreamProvider.family<Attendance?, String>((ref, commitmentId) {
      return ref
          .watch(attendanceRepositoryProvider)
          .watchForCommitment(commitmentId);
    });

final volunteerHoursProvider = FutureProvider<double>((ref) {
  final user = ref.watch(firebaseAuthProvider).currentUser;
  if (user == null) return Future.value(0);
  return ref.watch(attendanceRepositoryProvider).getVolunteerHours(user.uid);
});

class AttendanceRepository {
  AttendanceRepository({
    required FirebaseFirestore firestore,
    required FirebaseAuth auth,
  }) : _firestore = firestore,
       _auth = auth;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  Stream<Attendance?> watchForCommitment(String commitmentId) {
    return _firestore
        .collection('attendance')
        .doc(commitmentId)
        .snapshots()
        .map((snapshot) {
          final data = snapshot.data();
          return data == null ? null : Attendance.fromMap(commitmentId, data);
        });
  }

  Future<double> getVolunteerHours(String userId) async {
    final records = await _firestore
        .collection('attendance')
        .where('userId', isEqualTo: userId)
        .get();
    return records.docs.fold<double>(0, (total, document) {
      final data = document.data();
      final hours = data['volunteerHours'];
      return total +
          (data['status'] == AttendanceStatus.checkedOut.name && hours is num
              ? hours.toDouble()
              : 0);
    });
  }

  Future<void> checkInByToken(String scannedValue) async {
    await _requireAdmin();
    final token = _extractToken(scannedValue);
    final matches = await _firestore
        .collection('attendance')
        .where('qrToken', isEqualTo: token)
        .limit(2)
        .get();
    if (matches.docs.isEmpty) throw StateError('Code QR inconnu.');
    if (matches.docs.length != 1) {
      throw StateError('Le code QR est associé à plusieurs présences.');
    }

    final attendanceRef = matches.docs.single.reference;
    final commitmentRef = _firestore
        .collection('commitments')
        .doc(attendanceRef.id);
    await _firestore.runTransaction((transaction) async {
      final attendanceSnapshot = await transaction.get(attendanceRef);
      final commitmentSnapshot = await transaction.get(commitmentRef);
      if (!attendanceSnapshot.exists || !commitmentSnapshot.exists) {
        throw StateError('L’engagement lié au code QR est introuvable.');
      }
      final attendance = Attendance.fromMap(
        attendanceSnapshot.id,
        attendanceSnapshot.data()!,
      );
      final status = CommitmentStatus.parse(
        commitmentSnapshot.data()!['status'],
      );
      if (attendance.status != AttendanceStatus.expected ||
          status != CommitmentStatus.confirmed) {
        throw StateError('Cette présence a déjà été traitée.');
      }
      transaction.update(attendanceRef, {
        'status': AttendanceStatus.checkedIn.name,
        'checkInAt': DateTime.now(),
      });
    });
  }

  Future<double> checkOut(String commitmentId) async {
    await _requireAdmin();
    final attendanceRef = _firestore.collection('attendance').doc(commitmentId);
    final commitmentRef = _firestore
        .collection('commitments')
        .doc(commitmentId);
    return _firestore.runTransaction((transaction) async {
      final attendanceSnapshot = await transaction.get(attendanceRef);
      final commitmentSnapshot = await transaction.get(commitmentRef);
      if (!attendanceSnapshot.exists || !commitmentSnapshot.exists) {
        throw StateError('La présence est introuvable.');
      }
      final attendance = Attendance.fromMap(
        commitmentId,
        attendanceSnapshot.data()!,
      );
      final start = attendance.checkInAt;
      if (attendance.status != AttendanceStatus.checkedIn || start == null) {
        throw StateError('La personne doit d’abord être pointée à l’arrivée.');
      }
      final end = DateTime.now();
      final hours = Attendance.calculateVolunteerHours(start, end);
      transaction.update(attendanceRef, {
        'status': AttendanceStatus.checkedOut.name,
        'checkOutAt': end,
        'volunteerHours': hours,
      });
      transaction.update(commitmentRef, {
        'status': CommitmentStatus.completed.firestoreValue,
        'updatedAt': end,
      });
      return hours;
    });
  }

  Future<void> markAbsent(String commitmentId) async {
    await _requireAdmin();
    final attendanceRef = _firestore.collection('attendance').doc(commitmentId);
    final commitmentRef = _firestore
        .collection('commitments')
        .doc(commitmentId);
    await _firestore.runTransaction((transaction) async {
      final attendance = await transaction.get(attendanceRef);
      final commitment = await transaction.get(commitmentRef);
      if (!attendance.exists || !commitment.exists) {
        throw StateError('La présence est introuvable.');
      }
      final current = Attendance.fromMap(commitmentId, attendance.data()!);
      if (current.status != AttendanceStatus.expected) {
        throw StateError('Cette présence a déjà été traitée.');
      }
      transaction.update(attendanceRef, {
        'status': AttendanceStatus.absent.name,
      });
      transaction.update(commitmentRef, {
        'status': CommitmentStatus.noShow.firestoreValue,
        'updatedAt': DateTime.now(),
      });
    });
  }

  String _extractToken(String value) {
    final trimmed = value.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri != null && uri.scheme == 'waqt' && uri.host == 'check-in') {
      final token = uri.pathSegments.isEmpty ? '' : uri.pathSegments.last;
      if (token.isNotEmpty) return token;
    }
    if (RegExp(r'^[a-f0-9]{64}$').hasMatch(trimmed)) return trimmed;
    throw StateError('Le code scanné n’est pas un code Waqt Al Khayr valide.');
  }

  Future<void> _requireAdmin() async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Connectez-vous pour continuer.');
    final token = await user.getIdTokenResult();
    if (token.claims?['admin'] != true) {
      throw StateError('Le pointage est réservé à l’administration.');
    }
  }
}
