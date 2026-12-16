import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../commitments/data/commitment_repository.dart';
import '../../commitments/domain/commitment.dart';

final volunteerRepositoryProvider = Provider<VolunteerRepository>((ref) {
  return VolunteerRepository(ref.watch(commitmentRepositoryProvider));
});

class VolunteerRepository {
  const VolunteerRepository(this._commitments);

  final CommitmentRepository _commitments;

  Future<CommitmentStatus> joinMission({
    required String slotId,
  }) {
    return _commitments.reserveVolunteerSlot(
      slotId: slotId,
    );
  }

  Future<void> withdraw(String commitmentId) {
    return _commitments.cancel(commitmentId);
  }
}
