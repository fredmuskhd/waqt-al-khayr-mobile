import '../../commitments/domain/commitment.dart';

enum UserActionGroup { upcoming, inProgress, history }

class UserAction {
  const UserAction(this.commitment);

  final Commitment commitment;

  UserActionGroup get group {
    if (commitment.status.isHistory) return UserActionGroup.history;
    if (commitment.status == CommitmentStatus.confirmed) {
      return UserActionGroup.inProgress;
    }
    return UserActionGroup.upcoming;
  }
}
