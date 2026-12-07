import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';

import '../../../core/contracts/notification_event_bus.dart';
import '../../../core/services/local_notification_service.dart';
import '../../auth/data/auth_providers.dart';
import '../../user_preferences/domain/user_preferences.dart';
import '../domain/app_notification.dart';
import '../domain/mission_reminder_schedule.dart';

class NotificationRepository implements NotificationEventBus {
  NotificationRepository({
    required FirebaseFirestore firestore,
    required FirebaseAuth auth,
    required LocalNotificationService localNotifications,
  }) : _firestore = firestore,
       _auth = auth,
       _localNotifications = localNotifications;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final LocalNotificationService _localNotifications;
  final StreamController<NotificationEvent> _eventController =
      StreamController<NotificationEvent>.broadcast();

  void dispose() => _eventController.close();

  CollectionReference<Map<String, dynamic>> get _notifications =>
      _firestore.collection('notifications');

  Stream<List<AppNotification>> watchNotifications(String userId) {
    return _notifications
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map(
                (document) =>
                    AppNotification.fromMap(document.id, document.data()),
              )
              .toList(growable: false),
        );
  }

  Stream<NotificationPreferences> watchPreferences(String userId) {
    return _firestore
        .collection('notification_preferences')
        .doc(userId)
        .snapshots()
        .map((snapshot) => NotificationPreferences.fromMap(snapshot.data()));
  }

  Future<void> savePreferences(
    String userId,
    NotificationPreferences preferences,
  ) {
    return _firestore.collection('notification_preferences').doc(userId).set({
      ...preferences.toMap(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<String?> createForUser({
    required String userId,
    required String title,
    required String body,
    required NotificationCategory category,
    String? route,
    String? referenceId,
  }) async {
    final preferences = await _firestore
        .collection('notification_preferences')
        .doc(userId)
        .get();
    if (!NotificationPreferences.fromMap(preferences.data())
        .isEnabled(category)) {
      return null;
    }

    final notification = _notifications.doc();
    await notification.set({
      'userId': userId,
      'title': title,
      'body': body,
      'category': category.value,
      'route': route,
      'referenceId': referenceId,
      'isRead': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await _localNotifications.show(
      id: LocalNotificationService.stableId(notification.id),
      title: title,
      body: body,
      payload: route,
    );
    return notification.id;
  }

  Future<String?> scheduleForUser({
    required String userId,
    required String title,
    required String body,
    required NotificationCategory category,
    required DateTime scheduledAt,
    String? route,
    String? referenceId,
  }) async {
    final preferences = await _firestore
        .collection('notification_preferences')
        .doc(userId)
        .get();
    if (!NotificationPreferences.fromMap(preferences.data())
        .isEnabled(category)) {
      return null;
    }
    if (!scheduledAt.isAfter(DateTime.now())) {
      throw ArgumentError.value(
        scheduledAt,
        'scheduledAt',
        'La date du rappel doit être future.',
      );
    }

    final notification = _notifications.doc();
    await notification.set({
      'userId': userId,
      'title': title,
      'body': body,
      'category': category.value,
      'route': route,
      'referenceId': referenceId,
      'isRead': false,
      'createdAt': FieldValue.serverTimestamp(),
      'scheduledFor': Timestamp.fromDate(scheduledAt),
    });
    try {
      await _localNotifications.schedule(
        id: LocalNotificationService.stableId(notification.id),
        title: title,
        body: body,
        date: scheduledAt,
        payload: route,
      );
    } on UnsupportedError {
      await notification.delete();
      rethrow;
    } on PlatformException {
      await notification.delete();
      rethrow;
    }
    return notification.id;
  }

  Future<void> markAsRead(String notificationId) async {
    final notification = _notifications.doc(notificationId);
    final snapshot = await notification.get();
    final scheduledAt = snapshot.data()?['scheduledFor'];
    if (scheduledAt is Timestamp &&
        scheduledAt.toDate().isAfter(DateTime.now())) {
      throw StateError('Un rappel programmé ne peut pas être marqué comme lu.');
    }
    await notification.update({
      'isRead': true,
      'readAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> markAllAsRead(String userId) async {
    final snapshot = await _notifications
        .where('userId', isEqualTo: userId)
        .get();
    final now = DateTime.now();
    final unread = snapshot.docs
        .where((document) {
          final data = document.data();
          final scheduledFor = data['scheduledFor'];
          return data['isRead'] != true &&
              (scheduledFor is! Timestamp ||
                  !scheduledFor.toDate().isAfter(now));
        })
        .toList(growable: false);
    for (var start = 0; start < unread.length; start += 400) {
      final batch = _firestore.batch();
      for (final document in unread.skip(start).take(400)) {
        batch.update(document.reference, {
          'isRead': true,
          'readAt': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
    }
  }

  Future<void> delete(String notificationId) =>
      _deleteNotification(_notifications.doc(notificationId));

  Future<void> deleteAll(String userId) async {
    final snapshot = await _notifications
        .where('userId', isEqualTo: userId)
        .get();
    for (var start = 0; start < snapshot.docs.length; start += 400) {
      final batch = _firestore.batch();
      for (final document in snapshot.docs.skip(start).take(400)) {
        await _localNotifications.cancel(
          LocalNotificationService.stableId(document.id),
        );
        batch.delete(document.reference);
      }
      await batch.commit();
    }
  }

  Future<void> _deleteNotification(
    DocumentReference<Map<String, dynamic>> reference,
  ) async {
    await _localNotifications.cancel(
      LocalNotificationService.stableId(reference.id),
    );
    await reference.delete();
  }

  @override
  Stream<NotificationEvent> get events => _eventController.stream;

  @override
  Future<void> publish(NotificationEvent event) async {
    final currentUserId = _auth.currentUser?.uid;
    if (currentUserId == null || currentUserId != event.userId) {
      throw StateError(
        'Une notification ne peut être publiée que pour le compte connecté.',
      );
    }
    final details = switch (event.type) {
      NotificationEventType.commitmentCreated => (
        NotificationCategory.engagement,
        'Engagement confirmé',
        'Votre engagement solidaire a bien été enregistré.',
        '/actions',
      ),
      NotificationEventType.commitmentUpdated => (
        NotificationCategory.engagement,
        'Engagement mis à jour',
        'Le statut de votre engagement a évolué.',
        '/actions',
      ),
      NotificationEventType.missionReminder => (
        NotificationCategory.reminder,
        'Rappel de mission',
        'Votre prochaine mission bénévole approche.',
        '/actions',
      ),
      NotificationEventType.campaignPublished => (
        NotificationCategory.campaign,
        'Nouvelle campagne',
        'Une nouvelle campagne solidaire est disponible.',
        '/campaigns',
      ),
      NotificationEventType.campaignEndingSoon => (
        NotificationCategory.campaign,
        'Campagne bientôt terminée',
        'Une campagne que vous suivez se termine bientôt.',
        '/campaigns',
      ),
      NotificationEventType.campaignCompleted => (
        NotificationCategory.campaign,
        'Objectif atteint',
        'Une campagne que vous suivez vient de se terminer.',
        '/campaigns',
      ),
      NotificationEventType.urgentNeedChanged => (
        NotificationCategory.reminder,
        'Besoin urgent',
        'Un besoin prioritaire nécessite votre attention.',
        '/campaigns',
      ),
      NotificationEventType.needSatisfied => (
        NotificationCategory.campaign,
        'Besoin satisfait',
        'Un besoin auquel vous avez contribué vient d’être satisfait.',
        '/campaigns',
      ),
      NotificationEventType.newsPublished => (
        NotificationCategory.news,
        'Nouvelle actualité',
        'Une nouvelle information de la communauté est disponible.',
        '/posts',
      ),
    };
    final referenceId = event.referenceId ?? event.campaignId;
    if (event.type == NotificationEventType.missionReminder &&
        event.scheduledAt != null &&
        event.scheduledAt!.isAfter(DateTime.now())) {
      await scheduleForUser(
        userId: event.userId,
        title: details.$2,
        body: details.$3,
        category: details.$1,
        scheduledAt: event.scheduledAt!,
        route: details.$4,
        referenceId: referenceId,
      );
    } else {
      await createForUser(
        userId: event.userId,
        title: details.$2,
        body: details.$3,
        category: details.$1,
        route: details.$4,
        referenceId: referenceId,
      );
      if (event.type == NotificationEventType.commitmentCreated &&
          event.scheduledAt != null) {
        final now = DateTime.now();
        final hours = await _reminderHoursBefore(event.userId, mission: true);
        final reminderAt = missionReminderAt(
          startsAt: event.scheduledAt!,
          now: now,
          leadTime: Duration(hours: hours),
        );
        if (reminderAt != null) {
          if (reminderAt.isAfter(DateTime.now())) {
            await scheduleForUser(
              userId: event.userId,
              title: 'Rappel de mission',
              body: 'Votre mission bénévole commence bientôt.',
              category: NotificationCategory.reminder,
              scheduledAt: reminderAt,
              route: details.$4,
              referenceId: referenceId,
            );
          } else {
            await createForUser(
              userId: event.userId,
              title: 'Rappel de mission',
              body: 'Votre mission commence dans moins de $hours h.',
              category: NotificationCategory.reminder,
              route: details.$4,
              referenceId: referenceId,
            );
          }
        }
      } else if (event.type == NotificationEventType.campaignEndingSoon &&
          event.scheduledAt != null) {
        final hours = await _reminderHoursBefore(event.userId, mission: false);
        final reminderAt = event.scheduledAt!.subtract(Duration(hours: hours));
        if (reminderAt.isAfter(DateTime.now())) {
          await scheduleForUser(
            userId: event.userId,
            title: details.$2,
            body: 'Rappel : ${details.$3}',
            category: NotificationCategory.reminder,
            scheduledAt: reminderAt,
            route: details.$4,
            referenceId: referenceId,
          );
        }
      }
    }
    _eventController.add(event);
  }

  Future<int> _reminderHoursBefore(
    String userId, {
    required bool mission,
  }) async {
    final snapshot = await _firestore
        .collection('user_preferences')
        .doc(userId)
        .get();
    final preferences = UserPreferences.fromMap(snapshot.data());
    return mission
        ? preferences.missionReminderHoursBefore
        : preferences.campaignReminderHoursBefore;
  }
}

final notificationRepositoryProvider = Provider<NotificationRepository>((ref) {
  final repository = NotificationRepository(
    firestore: ref.watch(firestoreProvider),
    auth: ref.watch(firebaseAuthProvider),
    localNotifications: ref.watch(localNotificationServiceProvider),
  );
  ref.onDispose(repository.dispose);
  return repository;
});

final localNotificationServiceProvider = Provider<LocalNotificationService>(
  (ref) => LocalNotificationService(),
);

final notificationEventBusProvider = Provider<NotificationEventBus>((ref) {
  return ref.watch(notificationRepositoryProvider);
});

final userNotificationsProvider =
    StreamProvider.family<List<AppNotification>, String>((ref, userId) {
      return ref
          .watch(notificationRepositoryProvider)
          .watchNotifications(userId);
    });

final notificationPreferencesProvider =
    StreamProvider.family<NotificationPreferences, String>((ref, userId) {
      return ref.watch(notificationRepositoryProvider).watchPreferences(userId);
    });
