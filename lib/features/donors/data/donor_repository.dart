import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/contracts/need_availability_reader.dart';
import '../../auth/data/auth_providers.dart';
import '../../commitments/data/commitment_repository.dart';
import '../domain/need_availability.dart';

final donorRepositoryProvider = Provider<DonorRepository>((ref) {
  return DonorRepository(
    firestore: ref.watch(firestoreProvider),
    commitments: ref.watch(commitmentRepositoryProvider),
  );
});

final donorCampaignsProvider = StreamProvider<List<Map<String, dynamic>>>((
  ref,
) {
  return ref.watch(donorRepositoryProvider).watchAvailableCampaigns();
});

class DonorRepository implements NeedAvailabilityReader {
  const DonorRepository({
    required FirebaseFirestore firestore,
    required CommitmentRepository commitments,
  }) : _firestore = firestore,
       _commitments = commitments;

  final FirebaseFirestore _firestore;
  final CommitmentRepository _commitments;

  Stream<List<Map<String, dynamic>>> watchAvailableCampaigns() {
    return _firestore
        .collection('campaigns')
        .where('isPublished', isEqualTo: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => {'id': doc.id, ...doc.data()})
              .where((campaign) {
                final status = campaign['status'];
                return status == null ||
                    status == 'published' ||
                    status == 'active';
              })
              .toList(),
        );
  }

  Stream<List<Map<String, dynamic>>> watchCampaignNeeds(String campaignId) {
    return _firestore
        .collection('needs')
        .where('campaignId', isEqualTo: campaignId)
        .where('isOpen', isEqualTo: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => {'id': doc.id, ...doc.data()})
              .toList(),
        );
  }

  Stream<double> watchAvailableQuantity(String needId) {
    final needRef = _firestore.collection('needs').doc(needId);
    final balanceRef = _firestore
        .collection('need_pledge_balances')
        .doc(needId);
    late StreamSubscription<DocumentSnapshot<Map<String, dynamic>>> needSub;
    late StreamSubscription<DocumentSnapshot<Map<String, dynamic>>> balanceSub;
    Map<String, dynamic>? needData;
    Map<String, dynamic>? balanceData;
    var hasNeed = false;
    var hasBalance = false;
    late StreamController<double> controller;

    void emit() {
      if (!hasNeed || !hasBalance || controller.isClosed) return;
      try {
        controller.add(
          NeedAvailability(
            baseQuantity: NeedAvailability.baseQuantityFrom(needData!),
            reservedQuantity: NeedAvailability.reservedQuantityFrom(
              balanceData,
            ),
          ).availableQuantity,
        );
      } catch (error, stackTrace) {
        controller.addError(error, stackTrace);
      }
    }

    controller = StreamController<double>(
      onListen: () {
        needSub = needRef.snapshots().listen((snapshot) {
          if (!snapshot.exists) {
            hasNeed = false;
            controller.addError(StateError('Ce besoin n’existe plus.'));
            return;
          }
          needData = snapshot.data();
          hasNeed = true;
          emit();
        }, onError: controller.addError);
        balanceSub = balanceRef.snapshots().listen((snapshot) {
          balanceData = snapshot.data();
          hasBalance = true;
          emit();
        }, onError: controller.addError);
      },
      onCancel: () async {
        await needSub.cancel();
        await balanceSub.cancel();
      },
    );
    return controller.stream;
  }

  @override
  Future<double> getAvailableQuantity(String needId) async {
    final needSnapshot = await _firestore.collection('needs').doc(needId).get();
    if (!needSnapshot.exists) throw StateError('Ce besoin n’existe plus.');
    final balanceSnapshot = await _firestore
        .collection('need_pledge_balances')
        .doc(needId)
        .get();
    return NeedAvailability(
      baseQuantity: NeedAvailability.baseQuantityFrom(needSnapshot.data()!),
      reservedQuantity: NeedAvailability.reservedQuantityFrom(
        balanceSnapshot.data(),
      ),
    ).availableQuantity;
  }

  Future<String> makePledge({
    required String campaignId,
    required String campaignTitle,
    required String needId,
    required String needTitle,
    required double quantity,
    required String unit,
  }) {
    return _commitments.createDonation(
      campaignId: campaignId,
      campaignTitle: campaignTitle,
      needId: needId,
      needTitle: needTitle,
      quantity: quantity,
      unit: unit,
    );
  }
}
