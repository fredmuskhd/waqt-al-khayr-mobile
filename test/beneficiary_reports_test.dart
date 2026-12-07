import 'package:flutter_test/flutter_test.dart';
import 'package:waqt_al_khayr_mobile/features/beneficiaries/domain/beneficiary.dart';
import 'package:waqt_al_khayr_mobile/features/notifications/domain/mission_reminder_schedule.dart';
import 'package:waqt_al_khayr_mobile/features/reports/domain/report.dart';

void main() {
  group('Beneficiary', () {
    test('parses a family record and preserves household size', () {
      final beneficiary = Beneficiary.fromMap('family-1', {
        'name': 'Famille A-014',
        'kind': 'family',
        'householdSize': 5,
        'isActive': true,
        'createdAt': DateTime(2026, 12, 1),
        'updatedAt': DateTime(2026, 12, 2),
      });

      expect(beneficiary.id, 'family-1');
      expect(beneficiary.kind, BeneficiaryKind.family);
      expect(beneficiary.householdSize, 5);
      expect(beneficiary.toMap()['name'], 'Famille A-014');
    });

    test('rejects records without timestamps', () {
      expect(
        () => Beneficiary.fromMap('person-1', {
          'name': 'Amina',
          'kind': 'person',
          'householdSize': 1,
          'isActive': true,
        }),
        throwsFormatException,
      );
    });

    test('rejects a person record with a household size above one', () {
      expect(
        () => Beneficiary.fromMap('person-1', {
          'name': 'Amina',
          'kind': 'person',
          'householdSize': 2,
          'isActive': true,
        }),
        throwsFormatException,
      );
    });
  });

  group('ReportAnalytics', () {
    test('reads the persisted transactionType field for quantity reports', () {
      final quantities = [
        ReportAnalytics.quantityFromTransaction({
          'transactionType': 'received',
          'quantity': 8,
        }),
        ReportAnalytics.quantityFromTransaction({
          'transactionType': 'distributed',
          'quantity': 3,
        }),
      ];

      expect(
        ReportAnalytics.sumQuantity(quantities, const {'received'}),
        8,
      );
      expect(
        ReportAnalytics.sumQuantity(quantities, const {'distributed'}),
        3,
      );
    });

    test(
      'counts only positive targets whose received quantity reached goal',
      () {
        expect(
          ReportAnalytics.countSatisfiedNeeds([
            {'targetQuantity': 50, 'receivedQuantity': 50},
            {'targetQuantity': 20, 'receivedQuantity': 19},
            {'targetQuantity': 0, 'receivedQuantity': 0},
            {'targetQuantity': '10', 'receivedQuantity': 10},
          ]),
          1,
        );
      },
    );

    test('groups attributed distributions by beneficiary, need and unit', () {
      final reports = ReportAnalytics.summarizeBeneficiaryAid(
        [
          {
            'transactionType': 'distributed',
            'beneficiaryId': 'family-1',
            'beneficiaryName': 'Famille A-014',
            'campaignId': 'campaign-1',
            'needId': 'rice',
            'needName': 'Riz',
            'quantity': 3,
            'unit': 'kg',
          },
          {
            'transactionType': 'distributed',
            'beneficiaryId': 'family-1',
            'beneficiaryName': 'Famille A-014',
            'campaignId': 'campaign-1',
            'needId': 'rice',
            'needName': 'Riz',
            'quantity': 2,
            'unit': 'kg',
          },
          {
            'transactionType': 'distributed',
            'beneficiaryId': 'family-1',
            'beneficiaryName': 'Famille A-014',
            'campaignId': 'campaign-1',
            'needId': 'oil',
            'needName': 'Huile',
            'quantity': 1,
            'unit': 'L',
          },
          {
            'transactionType': 'distributed',
            'campaignId': 'campaign-1',
            'needId': 'rice',
            'needName': 'Riz',
            'quantity': 100,
            'unit': 'kg',
          },
          {
            'transactionType': 'received',
            'beneficiaryId': 'family-1',
            'campaignId': 'campaign-1',
            'needId': 'rice',
            'quantity': 20,
            'unit': 'kg',
          },
        ],
        campaignTitles: const {'campaign-1': 'Ramadan solidaire'},
      );

      expect(reports, hasLength(2));
      expect(reports.first.beneficiaryName, 'Famille A-014');
      expect(reports.first.campaignTitle, 'Ramadan solidaire');
      expect(reports.first.needName, 'Huile');
      expect(reports.first.quantity, 1);
      expect(reports.last.needName, 'Riz');
      expect(reports.last.quantity, 5);
    });
  });

  group('mission reminders', () {
    final now = DateTime(2026, 12, 7, 12);

    test('schedules two hours before a future mission', () {
      expect(
        missionReminderAt(
          startsAt: now.add(const Duration(hours: 5)),
          now: now,
          leadTime: const Duration(hours: 2),
        ),
        now.add(const Duration(hours: 3)),
      );
    });

    test('returns now when the configured lead time has passed', () {
      expect(
        missionReminderAt(
          startsAt: now.add(const Duration(hours: 1)),
          now: now,
          leadTime: const Duration(hours: 2),
        ),
        now,
      );
    });

    test('does not schedule a reminder for a past mission', () {
      expect(
        missionReminderAt(
          startsAt: now.subtract(const Duration(minutes: 1)),
          now: now,
          leadTime: const Duration(hours: 2),
        ),
        isNull,
      );
    });
  });
}
