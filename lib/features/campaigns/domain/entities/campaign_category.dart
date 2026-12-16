/// Catégorie de campagne (conception §7.5).
class CampaignCategory {
  const CampaignCategory({
    required this.id,
    required this.name,
    this.description,
    this.iconName,
    this.isActive = true,
    this.position = 0,
  });

  final String id;
  final String name;
  final String? description;
  final String? iconName;
  final bool isActive;
  final int position;
}
