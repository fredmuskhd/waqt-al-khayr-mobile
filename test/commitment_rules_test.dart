import 'package:flutter_test/flutter_test.dart';
import 'package:waqt_al_khayr_mobile/features/commitments/domain/commitment_rules.dart';
import 'package:waqt_al_khayr_mobile/features/commitments/domain/entities/commitment.dart';
import 'package:waqt_al_khayr_mobile/features/volunteer/domain/entities/volunteer_slot.dart';

Commitment donation(double qty, CommitmentStatus status) => Commitment(
  id: 'd',
  userId: 'u1',
  campaignId: 'c1',
  needId: 'n1',
  type: CommitmentType.donation,
  quantity: qty,
  status: status,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

Commitment booking(String userId, CommitmentStatus status) => Commitment(
  id: 'b',
  userId: userId,
  campaignId: 'c1',
  slotId: 's1',
  type: CommitmentType.volunteer,
  status: status,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

VolunteerSlot slot(int capacity) => VolunteerSlot(
  id: 's1',
  campaignId: 'c1',
  locationId: 'l1',
  title: 'Distribution',
  startTime: DateTime(2026, 12, 1, 8),
  endTime: DateTime(2026, 12, 1, 10),
  capacity: capacity,
);

void main() {
  test('la quantité restante ignore les promesses annulées', () {
    final remaining = CommitmentRules.remainingQuantity(
      targetQuantity: 50,
      needCommitments: [
        donation(10, CommitmentStatus.pending),
        donation(20, CommitmentStatus.confirmed),
        donation(5, CommitmentStatus.cancelled),
      ],
    );
    expect(remaining, 20);
  });

  test('une promesse au-dessus du disponible est refusée', () {
    final error = CommitmentRules.validateDonation(
      quantity: 25,
      remaining: 20,
      campaignIsActive: true,
    );
    expect(error, isNotNull);
  });

  test('une promesse valide ne renvoie pas d\'erreur', () {
    final error = CommitmentRules.validateDonation(
      quantity: 15,
      remaining: 20,
      campaignIsActive: true,
    );
    expect(error, isNull);
  });

  test('un créneau complet refuse la réservation', () {
    final error = CommitmentRules.validateBooking(
      slot: slot(2),
      slotCommitments: [
        booking('a', CommitmentStatus.confirmed),
        booking('b', CommitmentStatus.pending),
      ],
      userId: 'c',
      campaignIsActive: true,
    );
    expect(error, 'Ce créneau est complet.');
  });

  test('une réservation annulée libère la place', () {
    final error = CommitmentRules.validateBooking(
      slot: slot(2),
      slotCommitments: [
        booking('a', CommitmentStatus.confirmed),
        booking('b', CommitmentStatus.cancelled),
      ],
      userId: 'c',
      campaignIsActive: true,
    );
    expect(error, isNull);
  });
}