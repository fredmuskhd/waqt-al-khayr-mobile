import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_theme.dart';
import '../../auth/data/auth_providers.dart';
import '../../auth/domain/user_profile.dart';
import '../data/profile_repository.dart';

class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authSessionProvider).asData?.value;
    final userId = session?.user?.uid;
    final isAdmin = session?.hasAdminClaim ?? false;
    if (userId == null) {
      return const Scaffold(
        body: Center(
          child: Text('Connectez-vous pour consulter votre profil.'),
        ),
      );
    }

    final profileValue = ref.watch(userProfileProvider(userId));
    final localPhotoPath = ref
        .watch(localProfilePhotoPathProvider(userId))
        .asData
        ?.value;
    final localCoverPhotoPath = ref
        .watch(localProfileCoverPhotoPathProvider(userId))
        .asData
        ?.value;
    final stats = ref.watch(personalActivityProvider(userId));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mon profil'),
        actions: [
          IconButton(
            tooltip: 'Modifier le profil',
            onPressed: profileValue.asData?.value == null
                ? null
                : () => _editDetails(
                    context,
                    ref,
                    userId,
                    profileValue.asData!.value!,
                  ),
            icon: const Icon(CupertinoIcons.pencil),
          ),
        ],
      ),
      body: profileValue.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Votre profil ne peut pas être chargé.'),
              TextButton(
                onPressed: () => ref.invalidate(userProfileProvider(userId)),
                child: const Text('Réessayer'),
              ),
            ],
          ),
        ),
        data: (profile) {
          if (profile == null) {
            return const Center(
              child: Text('Aucun profil n’est associé à ce compte.'),
            );
          }
          final coverPhotoUrl = profile.coverPhotoUrl;
          final ImageProvider<Object>? coverPhotoImage =
              localCoverPhotoPath != null
              ? FileImage(File(localCoverPhotoPath))
              : coverPhotoUrl == null || coverPhotoUrl.isEmpty
              ? null
              : NetworkImage(coverPhotoUrl);
          final ImageProvider<Object>? profilePhotoImage =
              localPhotoPath != null
              ? FileImage(File(localPhotoPath))
              : profile.photoUrl == null || profile.photoUrl!.isEmpty
              ? null
              : NetworkImage(profile.photoUrl!);
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.md),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFFE9F5EF),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: AppSpacing.xs,
                              ),
                              leading: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: SizedBox(
                                  width: 56,
                                  height: 56,
                                  child: coverPhotoImage == null
                                      ? const ColoredBox(
                                          color: Color(0xFFD8EDE2),
                                          child: Icon(
                                            CupertinoIcons.photo_on_rectangle,
                                            color: AppColors.forest,
                                          ),
                                        )
                                      : Image(
                                          image: coverPhotoImage,
                                          fit: BoxFit.cover,
                                          errorBuilder:
                                              (context, error, stackTrace) =>
                                                  const ColoredBox(
                                                    color: Color(0xFFD8EDE2),
                                                    child: Icon(
                                                      CupertinoIcons
                                                          .photo_on_rectangle,
                                                      color: AppColors.forest,
                                                    ),
                                                  ),
                                        ),
                                ),
                              ),
                              title: const Text('Photo de couverture'),
                              subtitle: Text(
                                coverPhotoImage == null
                                    ? 'Ajouter une image'
                                    : 'Appuyer pour la modifier',
                              ),
                              trailing: IconButton.filledTonal(
                                tooltip: 'Modifier la photo de couverture',
                                onPressed: () =>
                                    _changeCoverPhoto(context, ref, userId),
                                icon: const Icon(CupertinoIcons.camera),
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Stack(
                            children: [
                              CircleAvatar(
                                radius: 48,
                                backgroundColor: const Color(0xFFE9F5EF),
                                backgroundImage: profilePhotoImage,
                                child: profilePhotoImage == null
                                    ? const Icon(
                                        CupertinoIcons.person_fill,
                                        color: AppColors.forest,
                                        size: 40,
                                      )
                                    : null,
                              ),
                              Positioned(
                                right: 0,
                                bottom: 0,
                                child: IconButton.filled(
                                  tooltip: 'Modifier la photo',
                                  onPressed: () =>
                                      _changePhoto(context, ref, userId),
                                  icon: const Icon(CupertinoIcons.camera),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            profile.displayName,
                            style: Theme.of(context).textTheme.headlineMedium,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            profile.email,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          if (profile.phoneNumber.isNotEmpty) ...[
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              profile.phoneNumber,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ],
                          const SizedBox(height: AppSpacing.sm),
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: AppSpacing.xs,
                            children: [
                              for (final role in profile.roles)
                                Chip(
                                  label: Text(role.label),
                                  backgroundColor: const Color(0xFFE9F5EF),
                                  side: BorderSide.none,
                                ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          OutlinedButton.icon(
                            onPressed: () =>
                                _editDetails(context, ref, userId, profile),
                            icon: const Icon(CupertinoIcons.pencil),
                            label: const Text('Modifier mes informations'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    'Mon impact',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  stats.when(
                    loading: () => const Padding(
                      padding: EdgeInsets.all(AppSpacing.lg),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (error, stackTrace) => Card(
                      child: ListTile(
                        leading: const Icon(
                          CupertinoIcons.exclamationmark_circle,
                        ),
                        title: const Text(
                          'Les statistiques personnelles sont indisponibles.',
                        ),
                        subtitle: Text('$error'),
                        trailing: IconButton(
                          tooltip: 'Réessayer',
                          onPressed: () =>
                              ref.invalidate(personalActivityProvider(userId)),
                          icon: const Icon(CupertinoIcons.refresh),
                        ),
                      ),
                    ),
                    data: (activity) => Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        _PersonalMetric(
                          label: 'Promesses de don',
                          value: activity.donationCount,
                          icon: CupertinoIcons.heart_fill,
                        ),
                        _PersonalMetric(
                          label: 'Engagements',
                          value: activity.commitmentCount,
                          icon: CupertinoIcons.checkmark_circle_fill,
                        ),
                        _PersonalMetric(
                          label: 'En cours',
                          value: activity.activeCommitmentCount,
                          icon: CupertinoIcons.clock_fill,
                        ),
                        _PersonalMetric(
                          label: 'Missions',
                          value: activity.missionCount,
                          icon: CupertinoIcons.hand_raised_fill,
                        ),
                        _PersonalMetric(
                          label: 'Présences',
                          value: activity.attendanceCount,
                          icon:
                              CupertinoIcons.person_crop_circle_badge_checkmark,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  _ProfileLink(
                    icon: CupertinoIcons.heart,
                    title: 'Mes favoris',
                    subtitle: 'Campagnes que vous souhaitez suivre',
                    onTap: () => context.push(
                      isAdmin ? '/admin/favorites' : '/favorites',
                    ),
                  ),
                  _ProfileLink(
                    icon: CupertinoIcons.rosette,
                    title: 'Passeport solidaire',
                    subtitle: 'Badges et progression de vos actions',
                    onTap: () =>
                        context.push(isAdmin ? '/admin/passport' : '/passport'),
                  ),
                  _ProfileLink(
                    icon: CupertinoIcons.lock_rotation,
                    title: 'Modifier le mot de passe',
                    subtitle: 'Sécurité de votre compte',
                    onTap: () => context.push('/change-password'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _editDetails(
    BuildContext context,
    WidgetRef ref,
    String userId,
    UserProfile profile,
  ) async {
    final name = TextEditingController(text: profile.displayName);
    final phone = TextEditingController(text: profile.phoneNumber);
    final formKey = GlobalKey<FormState>();
    var saving = false;
    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Modifier mes informations'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Nom'),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Le nom est obligatoire.'
                      : null,
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Téléphone'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(context),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      setDialogState(() => saving = true);
                      try {
                        await ref
                            .read(profileRepositoryProvider)
                            .updateDetails(
                              userId: userId,
                              displayName: name.text,
                              phoneNumber: phone.text,
                            );
                        if (context.mounted) Navigator.pop(context);
                      } on FirebaseException catch (error) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                error is FirebaseAuthException
                                    ? 'Mise à jour du compte impossible : ${error.message}'
                                    : 'Modification impossible : ${error.message}',
                              ),
                            ),
                          );
                        }
                      } finally {
                        if (context.mounted) {
                          setDialogState(() => saving = false);
                        }
                      }
                    },
              child: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
    name.dispose();
    phone.dispose();
  }

  Future<void> _changePhoto(
    BuildContext context,
    WidgetRef ref,
    String userId,
  ) async {
    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1600,
      );
      if (image == null || !context.mounted) return;
      await ref
          .read(profileRepositoryProvider)
          .updatePhoto(userId: userId, image: image);
      ref.invalidate(localProfilePhotoPathProvider(userId));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Photo de profil mise à jour.')),
        );
      }
    } on FirebaseException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is FirebaseAuthException
                  ? 'Profil impossible à synchroniser : ${error.message}'
                  : 'Photo impossible à enregistrer (${error.code}) : ${error.message}',
            ),
          ),
        );
      }
    } on PlatformException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Sélection de photo impossible : ${error.message}'),
          ),
        );
      }
    } on FileSystemException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Photo impossible à enregistrer : ${error.message}'),
          ),
        );
      }
    } on StateError catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    }
  }

  Future<void> _changeCoverPhoto(
    BuildContext context,
    WidgetRef ref,
    String userId,
  ) async {
    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 2000,
      );
      if (image == null || !context.mounted) return;
      await ref
          .read(profileRepositoryProvider)
          .updateCoverPhoto(userId: userId, image: image);
      ref.invalidate(localProfileCoverPhotoPathProvider(userId));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Photo de couverture mise à jour.')),
        );
      }
    } on FirebaseException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is FirebaseAuthException
                  ? 'Profil impossible à synchroniser : ${error.message}'
                  : 'Photo impossible à enregistrer (${error.code}) : ${error.message}',
            ),
          ),
        );
      }
    } on PlatformException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Sélection de photo impossible : ${error.message}'),
          ),
        );
      }
    } on FileSystemException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Photo impossible à enregistrer : ${error.message}'),
          ),
        );
      }
    } on StateError catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    }
  }
}

class _PersonalMetric extends StatelessWidget {
  const _PersonalMetric({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final int value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 130,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: AppColors.forest),
              const SizedBox(height: AppSpacing.sm),
              Text('$value', style: Theme.of(context).textTheme.headlineMedium),
              Text(label, style: Theme.of(context).textTheme.bodyMedium),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileLink extends StatelessWidget {
  const _ProfileLink({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: Icon(icon, color: AppColors.forest),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(CupertinoIcons.chevron_right, size: 18),
        onTap: onTap,
      ),
    );
  }
}
