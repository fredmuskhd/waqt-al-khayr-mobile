import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/auth_providers.dart';
import '../domain/report.dart';

class ReportRepository {
  ReportRepository(this._firestore);

  final FirebaseFirestore _firestore;

  Future<ReportSummary> loadSummary(ReportPeriod period) async {
    final snapshots = await Future.wait([
      _firestore.collection('campaigns').get(),
      _firestore.collection('commitments').get(),
      _firestore.collection('donations').get(),
      _firestore.collection('volunteer_slots').get(),
      _firestore.collection('volunteers').get(),
      _firestore.collection('needs').get(),
      _firestore.collection('need_transactions').get(),
    ]);
    final now = DateTime.now();
    final cutoff = switch (period) {
      ReportPeriod.week => now.subtract(const Duration(days: 7)),
      ReportPeriod.month => now.subtract(const Duration(days: 30)),
      ReportPeriod.year => DateTime(now.year, now.month - 11),
      ReportPeriod.all => null,
    };

    List<QueryDocumentSnapshot<Map<String, dynamic>>> withinPeriod(
      QuerySnapshot<Map<String, dynamic>> snapshot,
    ) {
      return snapshot.docs
          .where(
            (document) => ReportAnalytics.isWithinPeriod(
              _dateOf(document.data()),
              cutoff,
            ),
          )
          .toList(growable: false);
    }

    final campaigns = snapshots[0].docs;
    final commitments = withinPeriod(snapshots[1]);
    final donations = withinPeriod(snapshots[2]);
    final donationCommitments = commitments
        .where((document) => document.data()['type'] == 'donation')
        .toList(growable: false);
    final volunteerCommitments = commitments
        .where((document) => document.data()['type'] == 'volunteer')
        .toList(growable: false);
    final volunteerSlots = withinPeriod(snapshots[3]);
    final volunteers = withinPeriod(snapshots[4]);
    final needs = snapshots[5].docs;
    final transactions = withinPeriod(snapshots[6]);
    final campaignTitles = {
      for (final campaign in campaigns)
        campaign.id:
            _stringField(campaign.data(), const ['title', 'name']) ??
            'Campagne ${campaign.id}',
    };
    final satisfiedNeedCount = ReportAnalytics.countSatisfiedNeeds(
      needs.map((document) => document.data()),
    );
    final beneficiaryAid = ReportAnalytics.summarizeBeneficiaryAid(
      transactions.map((document) => document.data()),
      campaignTitles: campaignTitles,
    );

    final donorIds = <String>{};
    for (final document in [...donations, ...donationCommitments]) {
      final userId = _stringField(document.data(), const ['userId', 'donorId']);
      if (userId != null) donorIds.add(userId);
    }
    final volunteerIds = <String>{};
    for (final document in [
      ...volunteerCommitments,
      ...volunteers,
      ...volunteerSlots,
    ]) {
      final userId = _stringField(document.data(), const [
        'userId',
        'volunteerId',
      ]);
      if (userId != null) volunteerIds.add(userId);
    }

    final recent = commitments.toList()
      ..sort((a, b) {
        final aDate = _dateOf(a.data());
        final bDate = _dateOf(b.data());
        if (aDate == null) return 1;
        if (bDate == null) return -1;
        return bDate.compareTo(aDate);
      });

    final completedCampaigns = campaigns.where(_isCompletedCampaign).length;
    final campaignReports =
        campaigns
            .map((campaign) {
              final campaignId = campaign.id;
              final data = campaign.data();
              final campaignDonations = [
                ...donations.where(
                  (document) => _campaignId(document.data()) == campaignId,
                ),
                ...donationCommitments.where(
                  (document) => _campaignId(document.data()) == campaignId,
                ),
              ];
              final campaignCommitments = commitments.where(
                (document) => _campaignId(document.data()) == campaignId,
              );
              final campaignTransactions = transactions
                  .where(
                    (document) => _campaignId(document.data()) == campaignId,
                  )
                  .map(
                    (document) => ReportAnalytics.quantityFromTransaction(
                      document.data(),
                    ),
                  );
              final campaignNeeds = needs
                  .where(
                    (document) => _campaignId(document.data()) == campaignId,
                  )
                  .map((document) => document.data());
              return CampaignReport(
                title:
                    _stringField(data, const ['title', 'name']) ??
                    'Campagne $campaignId',
                status:
                    _stringField(data, const ['status']) ??
                    (data['isActive'] == true ? 'Active' : 'Terminée'),
                donationCount: campaignDonations.length,
                commitmentCount: campaignCommitments.length,
                satisfiedNeedCount:
                    ReportAnalytics.countSatisfiedNeeds(campaignNeeds),
                receivedQuantity: ReportAnalytics.sumQuantity(
                  campaignTransactions,
                  const {'received', 'collection', 'collected'},
                ),
                distributedQuantity: ReportAnalytics.sumQuantity(
                  campaignTransactions,
                  const {'distributed', 'distribution', 'delivered'},
                ),
              );
            })
            .toList(growable: false)
          ..sort(
            (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
          );

    return ReportSummary(
      campaignCount: campaigns.length,
      activeCampaignCount: campaigns.where(_isActiveCampaign).length,
      completedCampaignCount: completedCampaigns,
      donorCount: donorIds.length,
      volunteerCount: volunteerIds.length,
      commitmentCount: commitments.length,
      receivedQuantity: _quantity(transactions, const {
        'received',
        'collection',
        'collected',
      }),
      distributedQuantity: _quantity(transactions, const {
        'distributed',
        'distribution',
        'delivered',
      }),
      satisfiedNeedCount: satisfiedNeedCount,
      beneficiaryAid: beneficiaryAid,
      urgentNeedCount: needs.where(_isUrgentNeed).length,
      activity: _buildActivity(
        [...donations, ...donationCommitments],
        volunteerCommitments,
        volunteers,
        now,
        period,
      ),
      recentEngagements: recent
          .take(5)
          .map((document) {
            final data = document.data();
            return RecentEngagement(
              title:
                  _stringField(data, const ['title', 'campaignName']) ??
                  'Engagement solidaire',
              subtitle:
                  _stringField(data, const ['status', 'type']) ?? 'Enregistré',
              createdAt: _dateOf(data),
            );
          })
          .toList(growable: false),
      campaignReports: campaignReports,
      period: period,
    );
  }

  bool _isActiveCampaign(QueryDocumentSnapshot<Map<String, dynamic>> document) {
    final data = document.data();
    final status = (data['status'] as String? ?? '').toLowerCase();
    return data['isActive'] == true ||
        const {'active', 'published', 'running', 'open'}.contains(status);
  }

  bool _isCompletedCampaign(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    final status = (data['status'] as String? ?? '').toLowerCase();
    return data['isCompleted'] == true ||
        const {'completed', 'finished', 'closed', 'ended'}.contains(status);
  }

  bool _isUrgentNeed(QueryDocumentSnapshot<Map<String, dynamic>> document) {
    final data = document.data();
    final priority = (data['priority'] as String? ?? '').toLowerCase();
    final status = (data['status'] as String? ?? '').toLowerCase();
    return (data['isUrgent'] == true ||
            const {'urgent', 'high', 'critical'}.contains(priority)) &&
        !const {'satisfied', 'completed', 'closed'}.contains(status);
  }

  double _quantity(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> transactions,
    Set<String> matchingTypes,
  ) {
    return ReportAnalytics.sumQuantity(
      transactions.map(
        (document) =>
            ReportAnalytics.quantityFromTransaction(document.data()),
      ),
      matchingTypes,
    );
  }

  List<ReportActivity> _buildActivity(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> donations,
    List<QueryDocumentSnapshot<Map<String, dynamic>>> volunteerSlots,
    List<QueryDocumentSnapshot<Map<String, dynamic>>> volunteers,
    DateTime now,
    ReportPeriod period,
  ) {
    final starts = switch (period) {
      ReportPeriod.week => List.generate(
        7,
        (index) => DateTime(now.year, now.month, now.day - (6 - index)),
      ),
      ReportPeriod.month => List.generate(
        6,
        (index) => DateTime(now.year, now.month, now.day - 29 + index * 5),
      ),
      ReportPeriod.year || ReportPeriod.all => List.generate(
        12,
        (index) => DateTime(now.year, now.month - 11 + index),
      ),
    };

    return List.generate(starts.length, (index) {
      final start = starts[index];
      final end = switch (period) {
        ReportPeriod.week => start.add(const Duration(days: 1)),
        ReportPeriod.month => start.add(const Duration(days: 5)),
        ReportPeriod.year ||
        ReportPeriod.all => DateTime(start.year, start.month + 1),
      };
      bool inBucket(QueryDocumentSnapshot<Map<String, dynamic>> document) =>
          ReportAnalytics.isWithinPeriod(
            _dateOf(document.data()),
            start,
            endExclusive: end,
          );
      return ReportActivity(
        label: switch (period) {
          ReportPeriod.week || ReportPeriod.month =>
            '${start.day.toString().padLeft(2, '0')}/${start.month.toString().padLeft(2, '0')}',
          ReportPeriod.year || ReportPeriod.all =>
            '${_monthLabel(start.month)} ${start.year.toString().substring(2)}',
        },
        donations: donations.where(inBucket).length,
        volunteers: [...volunteerSlots, ...volunteers].where(inBucket).length,
      );
    });
  }

  String _monthLabel(int month) => const [
    'Jan',
    'Fév',
    'Mar',
    'Avr',
    'Mai',
    'Juin',
    'Juil',
    'Août',
    'Sep',
    'Oct',
    'Nov',
    'Déc',
  ][month - 1];

  DateTime? _dateOf(Map<String, dynamic> data) {
    final value = data['createdAt'] ?? data['updatedAt'];
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }

  String? _campaignId(Map<String, dynamic> data) =>
      _stringField(data, const ['campaignId']);

  String? _stringField(Map<String, dynamic> data, List<String> fields) {
    for (final field in fields) {
      final value = data[field];
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
    return null;
  }
}

final reportRepositoryProvider = Provider<ReportRepository>((ref) {
  return ReportRepository(ref.watch(firestoreProvider));
});

final reportSummaryProvider =
    FutureProvider.family<ReportSummary, ReportPeriod>((ref, period) {
      return ref.watch(reportRepositoryProvider).loadSummary(period);
    });
