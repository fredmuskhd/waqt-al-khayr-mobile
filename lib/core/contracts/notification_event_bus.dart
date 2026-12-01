enum NotificationEventType {
  commitmentCreated,
  commitmentUpdated,
  campaignPublished,
  campaignCompleted,
  urgentNeedChanged,
}

class NotificationEvent {
  const NotificationEvent({
    required this.type,
    required this.userId,
    this.campaignId,
    this.referenceId,
  });

  final NotificationEventType type;
  final String userId;
  final String? campaignId;
  final String? referenceId;
}

abstract interface class NotificationEventBus {
  Stream<NotificationEvent> get events;

  Future<void> publish(NotificationEvent event);
}
