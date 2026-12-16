class WaitlistEntry {
  const WaitlistEntry({
    required this.commitmentId,
    required this.userId,
    required this.userName,
    required this.joinedAt,
  });

  final String commitmentId;
  final String userId;
  final String userName;
  final DateTime joinedAt;
}
