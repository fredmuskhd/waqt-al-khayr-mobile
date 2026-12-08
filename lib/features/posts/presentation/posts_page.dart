import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_theme.dart';
import '../../auth/data/auth_providers.dart';
import '../data/post_repository.dart';
import '../domain/post.dart';

class PostsPage extends ConsumerStatefulWidget {
  const PostsPage({required this.manage, super.key});

  final bool manage;

  @override
  ConsumerState<PostsPage> createState() => _PostsPageState();
}

class _PostsPageState extends ConsumerState<PostsPage> {
  String? _campaignId;

  @override
  Widget build(BuildContext context) {
    final posts = ref.watch(
      postFeedProvider((manage: widget.manage, campaignId: _campaignId)),
    );
    final campaigns = ref.watch(postCampaignsProvider(widget.manage));
    final userId = ref.watch(authSessionProvider).asData?.value.user?.uid;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.manage ? 'Gérer les actualités' : 'Actualités'),
        actions: [
          if (!widget.manage)
            IconButton(
              tooltip: 'Notifications',
              onPressed: () => context.push('/notifications'),
              icon: const Icon(CupertinoIcons.bell),
            ),
          if (widget.manage)
            IconButton(
              tooltip: 'Ajouter une actualité',
              onPressed: userId == null
                  ? null
                  : () => _editPost(
                      context,
                      authorId: userId,
                      campaigns: campaigns.asData?.value ?? const [],
                    ),
              icon: const Icon(CupertinoIcons.add),
            ),
        ],
      ),
      body: Column(
        children: [
          campaigns.when(
            loading: () => const SizedBox(height: AppSpacing.sm),
            error: (error, stackTrace) => const Padding(
              padding: EdgeInsets.all(AppSpacing.sm),
              child: Text('Les filtres de campagne sont indisponibles.'),
            ),
            data: (items) => Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                0,
              ),
              child: DropdownButtonFormField<String?>(
                initialValue: _campaignId,
                decoration: const InputDecoration(
                  labelText: 'Filtrer par campagne',
                  prefixIcon: Icon(CupertinoIcons.heart),
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Toutes les campagnes'),
                  ),
                  for (final item in items)
                    DropdownMenuItem<String?>(
                      value: item['id'],
                      child: Text(
                        item['title']!,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (id) => setState(() => _campaignId = id),
              ),
            ),
          ),
          Expanded(
            child: posts.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stackTrace) => _PostsError(
                onRetry: () => ref.invalidate(
                  postFeedProvider((
                    manage: widget.manage,
                    campaignId: _campaignId,
                  )),
                ),
              ),
              data: (items) {
                final visiblePosts = widget.manage
                    ? items
                    : items.where((post) => post.isPublished).toList();
                if (visiblePosts.isEmpty) {
                  return _PostsEmpty(manage: widget.manage);
                }
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: ListView.separated(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      itemCount: visiblePosts.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.md),
                      itemBuilder: (context, index) => _PostCard(
                        post: visiblePosts[index],
                        manage: widget.manage,
                        onOpen: () => context.push(
                          widget.manage
                              ? '/admin/posts/${visiblePosts[index].id}'
                              : '/posts/${visiblePosts[index].id}',
                        ),
                        onEdit: () => _editPost(
                          context,
                          authorId: userId,
                          post: visiblePosts[index],
                          campaigns: campaigns.asData?.value ?? const [],
                        ),
                        onDelete: () =>
                            _deletePost(context, visiblePosts[index]),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _editPost(
    BuildContext context, {
    String? authorId,
    Post? post,
    required List<Map<String, String>> campaigns,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (context) => _PostEditorDialog(
        post: post,
        campaigns: campaigns,
        onSave:
            ({
              required title,
              required body,
              required category,
              required isPublished,
              imageUrl,
              campaignId,
              required images,
            }) async {
              final repository = ref.read(postRepositoryProvider);
              if (post == null) {
                if (authorId == null) return;
                await repository.create(
                  title: title,
                  body: body,
                  category: category,
                  isPublished: isPublished,
                  imageUrl: imageUrl,
                  campaignId: campaignId,
                  authorId: authorId,
                  images: images,
                );
              } else {
                await repository.update(
                  postId: post.id,
                  title: title,
                  body: body,
                  category: category,
                  isPublished: isPublished,
                  imageUrl: imageUrl,
                  campaignId: campaignId,
                  images: images,
                );
              }
            },
      ),
    );
  }

  Future<void> _deletePost(BuildContext context, Post post) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer cette actualité ?'),
        content: const Text('Cette action est définitive.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await ref.read(postRepositoryProvider).delete(post.id);
    } on FirebaseException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Suppression impossible : ${error.message}')),
        );
      }
    }
  }
}

class _PostCard extends StatelessWidget {
  const _PostCard({
    required this.post,
    required this.manage,
    required this.onOpen,
    required this.onEdit,
    required this.onDelete,
  });

  final Post post;
  final bool manage;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _PostThumbnail(post: post, onTap: onOpen),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _CategoryLabel(post.category),
                    const Spacer(),
                    if (manage)
                      Text(
                        post.isPublished ? 'Publié' : 'Brouillon',
                        style: TextStyle(
                          color: post.isPublished
                              ? AppColors.forest
                              : AppColors.muted,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      )
                    else
                      Text(
                        _formatDate(post.createdAt),
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                InkWell(
                  onTap: onOpen,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        post.title,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        post.body,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    ],
                  ),
                ),
                if (manage) ...[
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton.icon(
                        onPressed: onEdit,
                        icon: const Icon(CupertinoIcons.pencil),
                        label: const Text('Modifier'),
                      ),
                      TextButton.icon(
                        onPressed: onDelete,
                        icon: const Icon(CupertinoIcons.trash),
                        label: const Text('Supprimer'),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.error,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PostThumbnail extends ConsumerWidget {
  const _PostThumbnail({required this.post, required this.onTap});

  final Post post;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(postMediaProvider(post.id))
        .when(
          loading: () => post.imageUrl == null
              ? const SizedBox.shrink()
              : _image(post.imageUrl!, onTap),
          error: (error, stackTrace) => post.imageUrl == null
              ? const SizedBox.shrink()
              : _image(post.imageUrl!, onTap),
          data: (media) {
            final urls = media.map((item) => item.url).toList();
            if (urls.isEmpty && post.imageUrl != null) urls.add(post.imageUrl!);
            if (urls.isEmpty) return const SizedBox.shrink();
            return InkWell(
              onTap: onTap,
              child: SizedBox(
                height: 190,
                child: PageView.builder(
                  itemCount: urls.length,
                  itemBuilder: (context, index) => _image(urls[index], onTap),
                ),
              ),
            );
          },
        );
  }

  Widget _image(String url, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Image.network(
        url,
        height: 190,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => Container(
          height: 110,
          color: const Color(0xFFE9F5EF),
          alignment: Alignment.center,
          child: const Icon(
            CupertinoIcons.photo,
            color: AppColors.forest,
            size: 30,
          ),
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
    return DecoratedBox(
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
    );
  }
}

class _PostsError extends StatelessWidget {
  const _PostsError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(CupertinoIcons.exclamationmark_circle, size: 38),
            const SizedBox(height: AppSpacing.md),
            const Text('Les actualités ne sont pas disponibles.'),
            TextButton(onPressed: onRetry, child: const Text('Réessayer')),
          ],
        ),
      ),
    );
  }
}

class _PostsEmpty extends StatelessWidget {
  const _PostsEmpty({required this.manage});

  final bool manage;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(CupertinoIcons.news, size: 42, color: AppColors.forest),
            const SizedBox(height: AppSpacing.md),
            Text(
              manage
                  ? 'Aucune actualité pour le moment.'
                  : 'Les nouvelles de la communauté arrivent bientôt.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ],
        ),
      ),
    );
  }
}

class _PostEditorDialog extends StatefulWidget {
  const _PostEditorDialog({
    required this.onSave,
    required this.campaigns,
    this.post,
  });

  final Post? post;
  final List<Map<String, String>> campaigns;
  final Future<void> Function({
    required String title,
    required String body,
    required String category,
    required bool isPublished,
    String? imageUrl,
    String? campaignId,
    required List<XFile> images,
  })
  onSave;

  @override
  State<_PostEditorDialog> createState() => _PostEditorDialogState();
}

class _PostEditorDialogState extends State<_PostEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.post?.title);
  late final _body = TextEditingController(text: widget.post?.body);
  late final _category = TextEditingController(
    text: widget.post?.category ?? 'Actualité',
  );
  late final _imageUrl = TextEditingController(text: widget.post?.imageUrl);
  late String? _campaignId = widget.post?.campaignId;
  final List<XFile> _images = [];
  final ImagePicker _picker = ImagePicker();
  late bool _isPublished = widget.post?.isPublished ?? false;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _category.dispose();
    _imageUrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.post == null ? 'Nouvelle actualité' : 'Modifier l’actualité',
      ),
      content: SizedBox(
        width: 520,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _title,
                  decoration: const InputDecoration(labelText: 'Titre'),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Le titre est obligatoire.'
                      : null,
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _body,
                  minLines: 3,
                  maxLines: 6,
                  decoration: const InputDecoration(labelText: 'Contenu'),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Le contenu est obligatoire.'
                      : null,
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _category,
                  decoration: const InputDecoration(labelText: 'Catégorie'),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _imageUrl,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'URL de l’image (facultatif)',
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) return null;
                    final uri = Uri.tryParse(value.trim());
                    return uri != null &&
                            uri.isAbsolute &&
                            const {'http', 'https'}.contains(uri.scheme) &&
                            uri.host.isNotEmpty
                        ? null
                        : 'Saisissez une URL http(s) valide.';
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
                DropdownButtonFormField<String?>(
                  initialValue: _campaignId,
                  decoration: const InputDecoration(
                    labelText: 'Campagne associée (facultatif)',
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Aucune campagne'),
                    ),
                    if (_campaignId != null &&
                        !widget.campaigns.any(
                          (campaign) => campaign['id'] == _campaignId,
                        ))
                      DropdownMenuItem<String?>(
                        value: _campaignId,
                        child: Text('Campagne ${_campaignId!}'),
                      ),
                    for (final campaign in widget.campaigns)
                      DropdownMenuItem<String?>(
                        value: campaign['id'],
                        child: Text(
                          campaign['title']!,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (id) => setState(() => _campaignId = id),
                ),
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  onPressed: _saving ? null : _pickImages,
                  icon: const Icon(CupertinoIcons.photo_on_rectangle),
                  label: Text(
                    _images.isEmpty
                        ? 'Ajouter plusieurs photos'
                        : 'Ajouter des photos (${_images.length} sélectionnées)',
                  ),
                ),
                for (final (index, image) in _images.indexed)
                  ListTile(
                    dense: true,
                    leading: const Icon(CupertinoIcons.photo),
                    title: Text(
                      image.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: IconButton(
                      tooltip: 'Retirer',
                      onPressed: () => setState(() => _images.removeAt(index)),
                      icon: const Icon(CupertinoIcons.xmark),
                    ),
                  ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Publier immédiatement'),
                  value: _isPublished,
                  onChanged: (value) => setState(() => _isPublished = value),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Enregistrer'),
        ),
      ],
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await widget.onSave(
        title: _title.text,
        body: _body.text,
        category: _category.text.trim().isEmpty ? 'Actualité' : _category.text,
        isPublished: _isPublished,
        imageUrl: _imageUrl.text,
        campaignId: _campaignId,
        images: List.unmodifiable(_images),
      );
      if (mounted) Navigator.pop(context);
    } on FirebaseException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Enregistrement impossible : ${error.message}'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickImages() async {
    try {
      final selected = await _picker.pickMultiImage(
        limit: 8,
        imageQuality: 85,
        maxWidth: 2000,
      );
      if (mounted && selected.isNotEmpty) {
        setState(() => _images.addAll(selected));
      }
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Impossible de sélectionner les photos : $error'),
          ),
        );
      }
    }
  }
}

String _formatDate(DateTime? date) {
  if (date == null) return 'Récemment';
  return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
}
