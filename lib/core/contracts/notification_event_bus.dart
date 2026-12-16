enum NotificationEventType {
  commitmentCreated,
  commitmentUpdated,
  missionReminder,
  campaignPublished,
  campaignEndingSoon,
  campaignCompleted,
  urgentNeedChanged,
  needSatisfied,
  newsPublished,
}

class NotificationEvent {
  const NotificationEvent({
    required this.type,
    required this.userId,
    this.campaignId,
    this.referenceId,
    this.scheduledAt,
  });

  final NotificationEventType type;
  final String userId;
  final String? campaignId;
  final String? referenceId;
  final DateTime? scheduledAt;
}

abstract interface class NotificationEventBus {
  Stream<NotificationEvent> get events;

  Future<void> publish(NotificationEvent event);
}
