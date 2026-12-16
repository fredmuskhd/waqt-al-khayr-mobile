abstract interface class CommitmentSummaryReader {
  Future<int> getCompletedCommitmentsCount(String userId);

  Future<int> getTotalVolunteerHours(String userId);

  Future<int> getActiveCommitmentsCount();
}
