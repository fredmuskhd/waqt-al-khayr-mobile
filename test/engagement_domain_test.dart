import 'package:flutter_test/flutter_test.dart';
import 'package:waqt_al_khayr_mobile/features/attendance/domain/attendance.dart';
import 'package:waqt_al_khayr_mobile/features/commitments/domain/commitment.dart';
import 'package:waqt_al_khayr_mobile/features/donors/domain/need_availability.dart';
import 'package:waqt_al_khayr_mobile/features/volunteer_slots/domain/volunteer_slot.dart';

void main() {
  group('commitment status transitions', () {
    test('serializes the absence status using the Firestore contract', () {
      expect(CommitmentStatus.noShow.firestoreValue, 'no_show');
      expect(CommitmentStatus.parse('no_show'), CommitmentStatus.noShow);
      expect(CommitmentStatus.parse('noShow'), CommitmentStatus.noShow);
    });

    test('allows confirmation and rejection from pending', () {
      expect(
        CommitmentStatus.pending.canTransitionTo(CommitmentStatus.confirmed),
        isTrue,
      );
      expect(
        CommitmentStatus.pending.canTransitionTo(CommitmentStatus.rejected),
        isTrue,
      );
      expect(
        CommitmentStatus.pending.canTransitionTo(CommitmentStatus.completed),
        isFalse,
      );
    });

    test('does not reopen terminal commitments', () {
      expect(
        CommitmentStatus.completed.canTransitionTo(CommitmentStatus.confirmed),
        isFalse,
      );
      expect(
        CommitmentStatus.cancelled.canTransitionTo(CommitmentStatus.completed),
        isFalse,
      );
    });

    test('places reservations on a waitlist only when the slot is full', () {
      expect(
        CommitmentStatus.forVolunteerReservation(capacity: 3, reservedCount: 2),
        CommitmentStatus.confirmed,
      );
      expect(
        CommitmentStatus.forVolunteerReservation(capacity: 3, reservedCount: 3),
        CommitmentStatus.waitlisted,
      );
      expect(
        () => CommitmentStatus.forVolunteerReservation(
          capacity: 3,
          reservedCount: 4,
        ),
        throwsArgumentError,
      );
    });
  });

  test('slot availability never drops below zero', () {
    final slot = VolunteerSlot(
      id: 'slot-1',
      campaignId: 'campaign-1',
      campaignTitle: 'Aide alimentaire',
      title: 'Distribution',
      startsAt: DateTime(2026, 8, 1, 9),
      endsAt: DateTime(2026, 8, 1, 12),
      capacity: 4,
      reservedCount: 4,
      isOpen: true,
    );

    expect(slot.availablePlaces, 0);
  });

  group('donation availability', () {
    test('subtracts recorded receipts before subtracting promises', () {
      expect(
        NeedAvailability.baseQuantityFrom({
          'targetQuantity': 20,
          'receivedQuantity': 7,
        }),
        13,
      );
    });

    test('does not expose more availability than remains after promises', () {
      const availability = NeedAvailability(
        baseQuantity: 10,
        reservedQuantity: 4.5,
      );
      expect(availability.availableQuantity, 5.5);
      expect(
        const NeedAvailability(
          baseQuantity: 2,
          reservedQuantity: 3,
        ).availableQuantity,
        0,
      );
    });

    test(
      'rejects unknown quantity shapes instead of assuming unlimited stock',
      () {
        expect(
          () => NeedAvailability.baseQuantityFrom({'isOpen': true}),
          throwsFormatException,
        );
      },
    );
  });

  test('volunteer hours are calculated from elapsed whole minutes', () {
    final start = DateTime(2026, 8, 1, 9);
    final end = start.add(const Duration(minutes: 95));

    expect(Attendance.calculateVolunteerHours(start, end), 95 / 60);
    expect(
      () => Attendance.calculateVolunteerHours(end, start),
      throwsArgumentError,
    );
  });
}
