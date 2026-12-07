import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waqt_al_khayr_mobile/core/services/local_notification_service.dart';
import 'package:waqt_al_khayr_mobile/features/locations/domain/location.dart';
import 'package:waqt_al_khayr_mobile/features/map/domain/map_point.dart';
import 'package:waqt_al_khayr_mobile/features/notifications/domain/app_notification.dart';
import 'package:waqt_al_khayr_mobile/features/posts/domain/post.dart';
import 'package:waqt_al_khayr_mobile/features/profile/data/profile_repository.dart';
import 'package:waqt_al_khayr_mobile/features/reports/domain/report.dart';

void main() {
  group('personal activity stats', () {
    test('empty activity returns zeroes', () {
      final stats = PersonalActivityStats.fromRecords(
        commitments: const [],
        attendanceRecords: const [],
      );

      expect(stats.donationCount, 0);
      expect(stats.commitmentCount, 0);
      expect(stats.activeCommitmentCount, 0);
      expect(stats.missionCount, 0);
      expect(stats.attendanceCount, 0);
    });

    test('counts own commitment types and completed attendance records', () {
      final stats = PersonalActivityStats.fromRecords(
        commitments: [
          {'type': 'donation', 'status': 'pending'},
          {'type': 'volunteer', 'status': 'confirmed'},
          {'type': 'volunteer', 'status': 'no_show'},
        ],
        attendanceRecords: [
          {'status': 'expected'},
          {'status': 'checkedIn'},
          {'status': 'checkedOut'},
        ],
      );

      expect(stats.donationCount, 1);
      expect(stats.commitmentCount, 3);
      expect(stats.activeCommitmentCount, 2);
      expect(stats.missionCount, 2);
      expect(stats.attendanceCount, 2);
    });
  });

  test('map distance is measured in kilometers along the earth surface', () {
    final point = MapPoint(
      id: 'place',
      name: 'Point',
      address: '',
      latitude: 0,
      longitude: 1,
      type: LocationType.collection,
      description: '',
      phoneNumber: '',
      openingHours: const {},
    );

    expect(point.distanceKilometersFrom(0, 0), closeTo(111.2, 0.3));
    expect(point.distanceKilometersFrom(0, 1), 0);
  });

  test('post campaign filter includes only matching and unfiltered posts', () {
    final post = Post(
      id: 'post',
      title: 'Actualité',
      body: 'Message',
      createdAt: null,
      isPublished: true,
      campaignId: 'campaign-a',
    );

    expect(post.matchesCampaign(null), isTrue);
    expect(post.matchesCampaign('campaign-a'), isTrue);
    expect(post.matchesCampaign('campaign-b'), isFalse);
  });

  test(
    'report calculations include matching quantities and date boundaries',
    () {
      expect(
        ReportAnalytics.sumQuantity(
          const [
            ReportQuantity('received', 12),
            ReportQuantity('Collected', 3.5),
            ReportQuantity('distributed', 8),
          ],
          {'received', 'collected'},
        ),
        15.5,
      );

      final cutoff = DateTime(2026, 3, 10);
      final end = DateTime(2026, 3, 11);
      expect(
        ReportAnalytics.isWithinPeriod(cutoff, cutoff, endExclusive: end),
        isTrue,
      );
      expect(
        ReportAnalytics.isWithinPeriod(end, cutoff, endExclusive: end),
        isFalse,
      );
      expect(
        ReportAnalytics.isWithinPeriod(null, cutoff, endExclusive: end),
        isFalse,
      );
    },
  );

  test('scheduled notifications reject unsupported and past dates', () {
    final now = DateTime(2026, 3, 10, 12);
    expect(
      () => LocalNotificationService.validateScheduledDate(
        date: now.add(const Duration(hours: 1)),
        now: now,
        isWeb: true,
        platform: TargetPlatform.android,
      ),
      throwsUnsupportedError,
    );
    expect(
      () => LocalNotificationService.validateScheduledDate(
        date: now,
        now: now,
        isWeb: false,
        platform: TargetPlatform.android,
      ),
      throwsArgumentError,
    );
    expect(
      () => LocalNotificationService.validateScheduledDate(
        date: now.add(const Duration(hours: 1)),
        now: now,
        isWeb: false,
        platform: TargetPlatform.linux,
      ),
      throwsUnsupportedError,
    );
  });

  test('scheduled notifications become visible only when due', () {
    final now = DateTime(2026, 3, 10, 12);
    final scheduled = AppNotification(
      id: 'notice',
      userId: 'user',
      title: 'Rappel',
      body: 'Mission bientôt',
      category: NotificationCategory.reminder,
      createdAt: now,
      scheduledFor: now.add(const Duration(hours: 1)),
      isRead: false,
    );

    expect(scheduled.isDueAt(now), isFalse);
    expect(scheduled.isDueAt(now.add(const Duration(hours: 1))), isTrue);
  });
}
