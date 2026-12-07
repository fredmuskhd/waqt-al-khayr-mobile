
class Favorite {
  const Favorite({
    required this.campaignId,
    required this.title,
    this.description = '',
    this.imageUrl,
    this.createdAt,
  });

  final String campaignId;
  final String title;
  final String description;
  final String? imageUrl;
  final DateTime? createdAt;
}
