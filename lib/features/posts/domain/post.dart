import 'package:cloud_firestore/cloud_firestore.dart';

class Post {
  const Post({
    required this.id,
    required this.title,
    required this.body,
    required this.createdAt,
    required this.isPublished,
    this.category = 'Actualité',
    this.imageUrl,
    this.campaignId,
    this.authorId,
  });

  final String id;
  final String title;
  final String body;
  final DateTime? createdAt;
  final bool isPublished;
  final String category;
  final String? imageUrl;
  final String? campaignId;
  final String? authorId;

  bool matchesCampaign(String? filterCampaignId) =>
      filterCampaignId == null || campaignId == filterCampaignId;

  factory Post.fromMap(String id, Map<String, dynamic> data) {
    if (data['title'] is! String || data['body'] is! String) {
      throw const FormatException(
        'Le titre et le contenu de l’actualité sont obligatoires.',
      );
    }
    final timestamp = data['createdAt'];
    return Post(
      id: id,
      title: data['title'] as String? ?? '',
      body: data['body'] as String? ?? '',
      createdAt: timestamp is Timestamp ? timestamp.toDate() : null,
      isPublished: data['isPublished'] as bool? ?? false,
      category: data['category'] as String? ?? 'Actualité',
      imageUrl: data['imageUrl'] as String?,
      campaignId: data['campaignId'] as String?,
      authorId: data['authorId'] as String?,
    );
  }
}
