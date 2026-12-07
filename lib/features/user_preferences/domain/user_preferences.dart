class UserPreferences {
  const UserPreferences({
    this.missionReminderHoursBefore = 24,
    this.campaignReminderHoursBefore = 24,
  });

  final int missionReminderHoursBefore;
  final int campaignReminderHoursBefore;

  factory UserPreferences.fromMap(Map<String, dynamic>? data) {
    if (data == null) return const UserPreferences();
    return UserPreferences(
      missionReminderHoursBefore:
          (data['missionReminderHoursBefore'] as num?)?.toInt() ?? 24,
      campaignReminderHoursBefore:
          (data['campaignReminderHoursBefore'] as num?)?.toInt() ?? 24,
    );
  }

  Map<String, Object> toMap() => {
    'missionReminderHoursBefore': missionReminderHoursBefore,
    'campaignReminderHoursBefore': campaignReminderHoursBefore,
  };
}
