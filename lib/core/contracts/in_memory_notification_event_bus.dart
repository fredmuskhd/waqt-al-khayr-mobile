import 'dart:async';

import 'notification_event_bus.dart';

class InMemoryNotificationEventBus implements NotificationEventBus {
  final _controller = StreamController<NotificationEvent>.broadcast();

  @override
  Stream<NotificationEvent> get events => _controller.stream;

  @override
  Future<void> publish(NotificationEvent event) async {
    if (!_controller.isClosed) _controller.add(event);
  }

  Future<void> dispose() => _controller.close();
}
