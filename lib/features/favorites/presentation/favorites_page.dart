
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../auth/data/auth_providers.dart';
import '../data/favorite_repository.dart';
import '../domain/favorite.dart';

class FavoritesPage extends ConsumerWidget {
  const FavoritesPage({this.isAdmin = false, super.key});

  final bool isAdmin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userId = ref.watch(authSessionProvider).asData?.value.user?.uid;
    if (userId == null) {
      return const Scaffold(
        body: Center(child: Text('Connectez-vous pour consulter vos favoris.')),
      );
    }
    final favorites = ref.watch(userFavoritesProvider(userId));
    return Scaffold(
      appBar: AppBar(title: const Text('Mes favoris')),
      body: favorites.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Vos favoris ne peuvent pas être chargés.'),
              TextButton(
                onPressed: () => ref.invalidate(userFavoritesProvider(userId)),
                child: const Text('Réessayer'),
              ),
            ],
          ),
        ),
        data: (items) => items.isEmpty
            ? _FavoritesEmpty(isAdmin: isAdmin)
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    itemCount: items.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, index) => _FavoriteCard(
                      favorite: items[index],
                      onRemove: () => _remove(
                        context,
                        ref,
                        userId,
                        items[index].campaignId,
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  Future<void> _remove(
    BuildContext context,
    WidgetRef ref,
    String userId,
    String campaignId,
  ) async {
    try {
      await ref.read(favoriteRepositoryProvider).remove(userId, campaignId);
    } on FirebaseException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Suppression impossible : ${error.message}')),
        );
      }
    }
  }
}

class _FavoriteCard extends StatelessWidget {
  const _FavoriteCard({required this.favorite, required this.onRemove});

  final Favorite favorite;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          if (favorite.imageUrl != null)
            Image.network(
              favorite.imageUrl!,
              height: 150,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => const SizedBox(
                height: 80,
                child: Center(child: Icon(CupertinoIcons.photo)),
              ),
            ),
          ListTile(
            leading: const Icon(
              CupertinoIcons.heart_fill,
              color: AppColors.forest,
            ),
            title: Text(favorite.title),
            subtitle: favorite.description.isEmpty
                ? null
                : Text(
                    favorite.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
            trailing: IconButton(
              tooltip: 'Retirer des favoris',
              onPressed: onRemove,
              icon: const Icon(CupertinoIcons.heart_slash),
            ),
          ),
        ],
      ),
    );
  }
}

class _FavoritesEmpty extends StatelessWidget {
  const _FavoritesEmpty({required this.isAdmin});

  final bool isAdmin;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              CupertinoIcons.heart,
              size: 44,
              color: AppColors.forest,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Aucune campagne enregistrée.',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.sm),
            const Text(
              'Ajoutez une campagne à vos favoris depuis son bouton de suivi.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.md),
            OutlinedButton.icon(
              onPressed: () => context.push(
                isAdmin ? '/admin/favorites/add' : '/favorites/add',
              ),
              icon: const Icon(CupertinoIcons.search),
              label: const Text('Découvrir les campagnes'),
            ),
          ],
        ),
      ),
    );
  }
}

class FavoriteCampaignPickerPage extends ConsumerWidget {
  const FavoriteCampaignPickerPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(favoriteCampaignCatalogProvider);
    final userId = ref.watch(authSessionProvider).asData?.value.user?.uid;
    return Scaffold(
      appBar: AppBar(title: const Text('Ajouter un favori')),
      body: catalog.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Les campagnes ne peuvent pas être chargées : $error'),
              TextButton(
                onPressed: () => ref.invalidate(favoriteCampaignCatalogProvider),
                child: const Text('Réessayer'),
              ),
            ],
          ),
        ),
        data: (items) => items.isEmpty
            ? const Center(
                child: Text('Aucune campagne publiée pour le moment.'),
              )
            : ListView.separated(
                padding: const EdgeInsets.all(AppSpacing.md),
                itemCount: items.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.sm),
                itemBuilder: (context, index) {
                  final campaign = items[index];
                  return Card(
                    child: ListTile(
                      leading: const Icon(
                        CupertinoIcons.heart,
                        color: AppColors.forest,
                      ),
                      title: Text(campaign['title']!),
                      subtitle: campaign['description']!.isEmpty
                          ? null
                          : Text(campaign['description']!),
                      trailing: userId == null
                          ? null
                          : FavoriteCampaignButton(
                              campaignId: campaign['id']!,
                              compact: true,
                            ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

class FavoriteCampaignButton extends ConsumerWidget {
  const FavoriteCampaignButton({
    required this.campaignId,
    this.compact = false,
    super.key,
  });

  final String campaignId;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userId = ref.watch(authSessionProvider).asData?.value.user?.uid;
    if (userId == null) return const SizedBox.shrink();
    final favorite = ref.watch(
      isCampaignFavoriteProvider((userId: userId, campaignId: campaignId)),
    );
    return favorite.when(
      loading: () => const SizedBox(
        width: 24,
        height: 24,
        child: CircularProgressIndicator(strokeWidth: 2),
      ),
      error: (error, stackTrace) => IconButton(
        tooltip: 'État du favori indisponible',
        onPressed: () => ref.invalidate(
          isCampaignFavoriteProvider(
            (userId: userId, campaignId: campaignId),
          ),
        ),
        icon: const Icon(CupertinoIcons.exclamationmark_circle),
      ),
      data: (isFavorite) => compact
          ? IconButton(
              tooltip: isFavorite ? 'Retirer des favoris' : 'Ajouter aux favoris',
              onPressed: () => _toggle(context, ref, userId, isFavorite),
              icon: Icon(
                isFavorite
                    ? CupertinoIcons.heart_fill
                    : CupertinoIcons.heart,
                color: isFavorite ? AppColors.forest : null,
              ),
            )
          : OutlinedButton.icon(
              onPressed: () => _toggle(context, ref, userId, isFavorite),
              icon: Icon(
                isFavorite
                    ? CupertinoIcons.heart_fill
                    : CupertinoIcons.heart,
              ),
              label: Text(
                isFavorite ? 'Retirer des favoris' : 'Ajouter aux favoris',
              ),
            ),
    );
  }

  Future<void> _toggle(
    BuildContext context,
    WidgetRef ref,
    String userId,
    bool isFavorite,
  ) async {
    try {
      final repository = ref.read(favoriteRepositoryProvider);
      if (isFavorite) {
        await repository.remove(userId, campaignId);
      } else {
        await repository.add(userId, campaignId);
      }
    } on FirebaseException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Mise à jour impossible : ${error.message}')),
        );
      }
    }
  }
}
