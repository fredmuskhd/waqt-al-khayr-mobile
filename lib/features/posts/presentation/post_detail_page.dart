import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../data/post_repository.dart';
import '../domain/post_media.dart';

class PostDetailPage extends ConsumerWidget {
  const PostDetailPage({required this.postId, this.manage = false, super.key});

  final String postId;
  final bool manage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final posts = ref.watch(
      postFeedProvider((manage: manage, campaignId: null)),
    );
    final media = ref.watch(postMediaProvider(postId));
    return Scaffold(
      appBar: AppBar(title: const Text('Actualité')),
      body: posts.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Cette actualité ne peut pas être chargée.'),
              TextButton(
                onPressed: () => ref.invalidate(
                  postFeedProvider((manage: manage, campaignId: null)),
                ),
                child: const Text('Réessayer'),
              ),
            ],
          ),
        ),
        data: (items) {
          final post = items.where((item) => item.id == postId).firstOrNull;
          if (post == null) {
            return const Center(
              child: Text('Cette actualité est introuvable.'),
            );
          }
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.md),
                children: [
                  media.when(
                    loading: () => post.imageUrl == null
                        ? const SizedBox.shrink()
                        : _PostImage(url: post.imageUrl!),
                    error: (error, stackTrace) => Center(
                      child: Text('Les photos sont indisponibles : $error'),
                    ),
                    data: (items) =>
                        _MediaGallery(media: items, fallbackUrl: post.imageUrl),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _CategoryLabel(post.category),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    post.title,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    _date(post.createdAt),
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  if (post.campaignId != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    _CampaignLabel(
                      campaignId: post.campaignId!,
                      manage: manage,
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  SelectableText(
                    post.body,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MediaGallery extends StatelessWidget {
  const _MediaGallery({required this.media, this.fallbackUrl});

  final List<PostMedia> media;
  final String? fallbackUrl;

  @override
  Widget build(BuildContext context) {
    final urls = media.map((item) => item.url).toList();
    if (urls.isEmpty && fallbackUrl != null) urls.add(fallbackUrl!);
    if (urls.isEmpty) return const SizedBox.shrink();
    if (urls.length == 1) return _PostImage(url: urls.single);
    return SizedBox(
      height: 260,
      child: PageView.builder(
        itemCount: urls.length,
        itemBuilder: (context, index) => Stack(
          fit: StackFit.expand,
          children: [
            _PostImage(url: urls[index]),
            Positioned(
              right: AppSpacing.sm,
              bottom: AppSpacing.sm,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 4,
                  ),
                  child: Text(
                    '${index + 1}/${urls.length}',
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PostImage extends StatelessWidget {
  const _PostImage({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadii.md),
      child: Image.network(
        url,
        height: 260,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => Container(
          height: 180,
          color: const Color(0xFFE9F5EF),
          alignment: Alignment.center,
          child: const Icon(CupertinoIcons.photo, color: AppColors.forest),
        ),
      ),
    );
  }
}

class _CategoryLabel extends StatelessWidget {
  const _CategoryLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xFFE9F5EF),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.forest,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _CampaignLabel extends ConsumerWidget {
  const _CampaignLabel({required this.campaignId, required this.manage});

  final String campaignId;
  final bool manage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final campaigns = ref.watch(postCampaignsProvider(manage));
    return campaigns.when(
      loading: () => const SizedBox.shrink(),
      error: (error, stackTrace) => Text(
        'La campagne associée n’a pas pu être chargée : $error',
        style: Theme.of(context).textTheme.bodyMedium,
      ),
      data: (items) {
        final title = items
            .where((item) => item['id'] == campaignId)
            .map((item) => item['title']!)
            .firstOrNull;
        if (title == null) return const SizedBox.shrink();
        return Row(
          children: [
            const Icon(CupertinoIcons.heart, color: AppColors.forest, size: 18),
            const SizedBox(width: AppSpacing.xs),
            Text('Campagne : $title'),
          ],
        );
      },
    );
  }
}

String _date(DateTime? date) {
  if (date == null) return 'Publication récente';
  return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
}
