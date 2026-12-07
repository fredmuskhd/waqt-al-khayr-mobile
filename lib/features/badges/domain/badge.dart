class BadgeDefinition {
  const BadgeDefinition({
    required this.id,
    required this.title,
    required this.description,
    required this.threshold,
    required this.actionLabel,
  });

  final String id;
  final String title;
  final String description;
  final int threshold;
  final String actionLabel;

  Map<String, Object> toMap() => {
    'title': title,
    'description': description,
    'threshold': threshold,
    'actionLabel': actionLabel,
    'isActive': true,
  };
}

class PassportProgress {
  const PassportProgress({
    required this.definition,
    required this.progress,
    required this.isEarned,
    this.earnedAt,
  });

  final BadgeDefinition definition;
  final int progress;
  final bool isEarned;
  final DateTime? earnedAt;
}

class SolidarityPassport {
  const SolidarityPassport({
    required this.totalActions,
    required this.totalPoints,
    required this.badges,
  });

  final int totalActions;
  final int totalPoints;
  final List<PassportProgress> badges;
}
