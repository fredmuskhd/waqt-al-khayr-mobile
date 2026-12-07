enum ReportPeriod {
  week('7 derniers jours', 7),
  month('30 derniers jours', 30),
  year('12 derniers mois', 365),
  all('Depuis le début', null);

  const ReportPeriod(this.label, this.days);

  final String label;
  final int? days;
}

class ReportActivity {
  const ReportActivity({
    required this.label,
    required this.donations,
    required this.volunteers,
  });

  final String label;
  final int donations;
  final int volunteers;
}

class CampaignReport {
  const CampaignReport({
    required this.title,
    required this.status,
    required this.donationCount,
    required this.commitmentCount,
    required this.receivedQuantity,
    required this.distributedQuantity,
  });

  final String title;
  final String status;
  final int donationCount;
  final int commitmentCount;
  final double receivedQuantity;
  final double distributedQuantity;
}

class ReportQuantity {
  const ReportQuantity(this.type, this.value);

  final String type;
  final num value;
}

class ReportAnalytics {
  static double sumQuantity(
    Iterable<ReportQuantity> quantities,
    Set<String> matchingTypes,
  ) {
    return quantities.fold<double>(0, (total, item) {
      if (!matchingTypes.contains(item.type.toLowerCase())) return total;
      return total + item.value.toDouble();
    });
  }

  static bool isWithinPeriod(
    DateTime? date,
    DateTime? cutoff, {
    DateTime? endExclusive,
  }) {
    if (date == null || (cutoff != null && date.isBefore(cutoff))) return false;
    return endExclusive == null || date.isBefore(endExclusive);
  }
}

class RecentEngagement {
  const RecentEngagement({
    required this.title,
    required this.subtitle,
    required this.createdAt,
  });

  final String title;
  final String subtitle;
  final DateTime? createdAt;
}

class ReportSummary {
  const ReportSummary({
    required this.campaignCount,
    required this.activeCampaignCount,
    required this.completedCampaignCount,
    required this.donorCount,
    required this.volunteerCount,
    required this.commitmentCount,
    required this.receivedQuantity,
    required this.distributedQuantity,
    required this.urgentNeedCount,
    required this.activity,
    required this.recentEngagements,
    required this.campaignReports,
    required this.period,
  });

  final int campaignCount;
  final int activeCampaignCount;
  final int completedCampaignCount;
  final int donorCount;
  final int volunteerCount;
  final int commitmentCount;
  final double receivedQuantity;
  final double distributedQuantity;
  final int urgentNeedCount;
  final List<ReportActivity> activity;
  final List<RecentEngagement> recentEngagements;
  final List<CampaignReport> campaignReports;
  final ReportPeriod period;
}
