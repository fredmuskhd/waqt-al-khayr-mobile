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
    required this.satisfiedNeedCount,
    required this.receivedQuantity,
    required this.distributedQuantity,
  });

  final String title;
  final String status;
  final int donationCount;
  final int commitmentCount;
  final int satisfiedNeedCount;
  final double receivedQuantity;
  final double distributedQuantity;
}

class BeneficiaryAidReport {
  const BeneficiaryAidReport({
    required this.beneficiaryId,
    required this.beneficiaryName,
    required this.campaignId,
    required this.campaignTitle,
    required this.needId,
    required this.needName,
    required this.quantity,
    required this.unit,
  });

  final String beneficiaryId;
  final String beneficiaryName;
  final String campaignId;
  final String campaignTitle;
  final String needId;
  final String needName;
  final double quantity;
  final String unit;
}

class ReportQuantity {
  const ReportQuantity(this.type, this.value);

  final String type;
  final num value;
}

class ReportAnalytics {
  static ReportQuantity quantityFromTransaction(
    Map<String, dynamic> transaction,
  ) {
    final rawType =
        transaction['transactionType'] ??
        transaction['type'] ??
        transaction['direction'] ??
        transaction['action'];
    final rawQuantity =
        transaction['quantity'] ??
        transaction['amount'] ??
        transaction['units'];
    return ReportQuantity(
      rawType is String ? rawType : '',
      rawQuantity is num ? rawQuantity : 0,
    );
  }

  static int countSatisfiedNeeds(Iterable<Map<String, dynamic>> needs) {
    return needs.where((need) {
      final target = need['targetQuantity'];
      final received = need['receivedQuantity'];
      return target is num &&
          target.isFinite &&
          target > 0 &&
          received is num &&
          received.isFinite &&
          received >= target;
    }).length;
  }

  static List<BeneficiaryAidReport> summarizeBeneficiaryAid(
    Iterable<Map<String, dynamic>> transactions, {
    Map<String, String> campaignTitles = const {},
  }) {
    final totals =
        <
          ({
            String beneficiaryId,
            String campaignId,
            String needId,
            String unit,
          }),
          double
        >{};
    final names =
        <
          ({
            String beneficiaryId,
            String campaignId,
            String needId,
            String unit,
          }),
          ({String beneficiaryName, String needName})
        >{};

    for (final transaction in transactions) {
      if (transaction['transactionType'] != 'distributed') continue;
      final beneficiaryId = transaction['beneficiaryId'];
      final campaignId = transaction['campaignId'];
      final needId = transaction['needId'];
      final unit = transaction['unit'];
      final quantity = transaction['quantity'];
      if (beneficiaryId is! String ||
          beneficiaryId.isEmpty ||
          campaignId is! String ||
          needId is! String ||
          unit is! String ||
          quantity is! num ||
          !quantity.isFinite ||
          quantity <= 0) {
        continue;
      }

      final key = (
        beneficiaryId: beneficiaryId,
        campaignId: campaignId,
        needId: needId,
        unit: unit,
      );
      totals.update(
        key,
        (total) => total + quantity.toDouble(),
        ifAbsent: () => quantity.toDouble(),
      );
      final rawBeneficiaryName = transaction['beneficiaryName'];
      final rawNeedName = transaction['needName'];
      names[key] = (
        beneficiaryName: rawBeneficiaryName is String &&
                rawBeneficiaryName.trim().isNotEmpty
            ? rawBeneficiaryName.trim()
            : 'Bénéficiaire',
        needName: rawNeedName is String && rawNeedName.trim().isNotEmpty
            ? rawNeedName.trim()
            : 'Besoin',
      );
    }

    final reports = [
      for (final entry in totals.entries)
        BeneficiaryAidReport(
          beneficiaryId: entry.key.beneficiaryId,
          beneficiaryName: names[entry.key]!.beneficiaryName,
          campaignId: entry.key.campaignId,
          campaignTitle:
              campaignTitles[entry.key.campaignId] ??
              entry.key.campaignId,
          needId: entry.key.needId,
          needName: names[entry.key]!.needName,
          quantity: entry.value,
          unit: entry.key.unit,
        ),
    ];
    reports.sort((a, b) {
      final beneficiaryOrder = a.beneficiaryName
          .toLowerCase()
          .compareTo(b.beneficiaryName.toLowerCase());
      if (beneficiaryOrder != 0) return beneficiaryOrder;
      final needOrder = a.needName.toLowerCase().compareTo(
        b.needName.toLowerCase(),
      );
      return needOrder != 0 ? needOrder : a.campaignTitle.compareTo(b.campaignTitle);
    });
    return List<BeneficiaryAidReport>.unmodifiable(reports);
  }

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
    required this.satisfiedNeedCount,
    required this.beneficiaryAid,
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
  final int satisfiedNeedCount;
  final List<BeneficiaryAidReport> beneficiaryAid;
  final int urgentNeedCount;
  final List<ReportActivity> activity;
  final List<RecentEngagement> recentEngagements;
  final List<CampaignReport> campaignReports;
  final ReportPeriod period;
}
