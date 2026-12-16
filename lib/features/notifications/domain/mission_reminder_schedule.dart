DateTime? missionReminderAt({
  required DateTime startsAt,
  required DateTime now,
  required Duration leadTime,
}) {
  if (!startsAt.isAfter(now)) return null;
  final reminderAt = startsAt.subtract(leadTime);
  return reminderAt.isAfter(now) ? reminderAt : now;
}
