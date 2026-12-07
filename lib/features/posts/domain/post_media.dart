class PostMedia {
  const PostMedia({
    required this.id,
    required this.postId,
    required this.url,
    this.caption = '',
  });

  final String id;
  final String postId;
  final String url;
  final String caption;

  factory PostMedia.fromMap(String id, Map<String, dynamic> data) {
    if (data['postId'] is! String || data['url'] is! String) {
      throw const FormatException('Les informations du média sont invalides.');
    }
    return PostMedia(
      id: id,
      postId: data['postId'] as String,
      url: data['url'] as String,
      caption: data['caption'] as String? ?? '',
    );
  }
}
