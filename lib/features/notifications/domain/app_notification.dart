import 'package:cloud_firestore/cloud_firestore.dart';

enum NotificationCategory {
  engagement('engagement', 'Engagements'),
  campaign('campaign', 'Campagnes'),
  news('news', 'Actualités'),
  reminder('reminder', 'Rappels');

  const NotificationCategory(this.value, this.label);

  final String value;
  final String label;

  static NotificationCategory fromValue(Object? value) {
    return NotificationCategory.values.firstWhere(
      (category) => category.value == value,
      orElse: () => throw const FormatException(
        'La catégorie de notification enregistrée est inconnue.',
      ),
    );
  }
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.userId,
    required this.title,
    required this.body,
    required this.category,
    required this.createdAt,
    required this.isRead,
    this.scheduledFor,
    this.route,
    this.referenceId,
  });

  final String id;
  final String userId;
  final String title;
  final String body;
  final NotificationCategory category;
  final DateTime? createdAt;
  final bool isRead;
  final DateTime? scheduledFor;
  final String? route;
  final String? referenceId;

  bool isDueAt(DateTime now) =>
      scheduledFor == null || !scheduledFor!.isAfter(now);

  factory AppNotification.fromMap(String id, Map<String, dynamic> data) {
    if (data['userId'] is! String ||
        data['title'] is! String ||
        data['body'] is! String ||
        (data['title'] as String).trim().isEmpty ||
        (data['body'] as String).trim().isEmpty ||
        data['isRead'] is! bool) {
      throw const FormatException(
        'Les informations de la notification sont invalides.',
      );
    }
    final timestamp = data['createdAt'];
    return AppNotification(
      id: id,
      userId: data['userId'] as String,
      title: data['title'] as String,
      body: data['body'] as String,
      category: NotificationCategory.fromValue(data['category']),
      createdAt: timestamp is Timestamp ? timestamp.toDate() : null,
      isRead: data['isRead'] as bool,
      scheduledFor: data['scheduledFor'] is Timestamp
          ? (data['scheduledFor'] as Timestamp).toDate()
          : null,
      route: data['route'] as String?,
      referenceId: data['referenceId'] as String?,
    );
  }
}

class NotificationPreferences {
  const NotificationPreferences({
    this.engagement = true,
    this.campaign = true,
    this.news = true,
    this.reminder = true,
  });

  final bool engagement;
  final bool campaign;
  final bool news;
  final bool reminder;

  bool isEnabled(NotificationCategory category) => switch (category) {
    NotificationCategory.engagement => engagement,
    NotificationCategory.campaign => campaign,
    NotificationCategory.news => news,
    NotificationCategory.reminder => reminder,
  };

  factory NotificationPreferences.fromMap(Map<String, dynamic>? data) {
    if (data == null) return const NotificationPreferences();
    return NotificationPreferences(
      engagement: data['engagement'] as bool? ?? true,
      campaign: data['campaign'] as bool? ?? true,
      news: data['news'] as bool? ?? true,
      reminder: data['reminder'] as bool? ?? true,
    );
  }

  Map<String, Object> toMap() => {
    'engagement': engagement,
    'campaign': campaign,
    'news': news,
    'reminder': reminder,
  };

  NotificationPreferences copyWith({
    bool? engagement,
    bool? campaign,
    bool? news,
    bool? reminder,
  }) => NotificationPreferences(
    engagement: engagement ?? this.engagement,
    campaign: campaign ?? this.campaign,
    news: news ?? this.news,
    reminder: reminder ?? this.reminder,
  );
}
