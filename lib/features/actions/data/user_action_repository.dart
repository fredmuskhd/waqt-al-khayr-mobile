import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../commitments/data/commitment_repository.dart';
import '../domain/user_action.dart';

final userActionRepositoryProvider = Provider<UserActionRepository>((ref) {
  return UserActionRepository(ref.watch(commitmentRepositoryProvider));
});

final userActionsProvider = StreamProvider<List<UserAction>>((ref) {
  return ref.watch(userActionRepositoryProvider).watchForCurrentUser();
});

class UserActionRepository {
  const UserActionRepository(this._commitments);

  final CommitmentRepository _commitments;

  Stream<List<UserAction>> watchForCurrentUser() {
    return _commitments.watchForCurrentUser().map(
      (commitments) => commitments.map(UserAction.new).toList(),
    );
  }
}
