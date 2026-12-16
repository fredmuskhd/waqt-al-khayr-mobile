import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../auth/domain/user_profile.dart';
import '../data/user_management_repository.dart';
import '../domain/managed_user.dart';

class UsersPage extends ConsumerWidget {
  const UsersPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final users = ref.watch(managedUsersProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Gestion des utilisateurs')),
      body: users.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  CupertinoIcons.exclamationmark_circle,
                  color: AppColors.error,
                  size: 38,
                ),
                const SizedBox(height: AppSpacing.md),
                const Text(
                  'Les profils ne peuvent pas être chargés. Vérifiez que les règles Firestore autorisent la lecture aux administrateurs.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  _errorMessage(error),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                TextButton(
                  onPressed: () => ref.invalidate(managedUsersProvider),
                  child: const Text('Réessayer'),
                ),
              ],
            ),
          ),
        ),
        data: (items) => items.isEmpty
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.lg),
                  child: Text(
                    'Aucun profil utilisateur n’est encore enregistré dans Firestore.',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: ListView(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    children: [
                      Card(
                        child: ListTile(
                          leading: const Icon(
                            CupertinoIcons.person_2_fill,
                            color: AppColors.forest,
                          ),
                          title: const Text('Comptes enregistrés'),
                          trailing: Text(
                            '${items.length}',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      for (final user in items)
                        Card(
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: const Color(0xFFE9F5EF),
                              backgroundImage: user.photoUrl == null
                                  ? null
                                  : NetworkImage(user.photoUrl!),
                              child: user.photoUrl == null
                                  ? const Icon(
                                      CupertinoIcons.person_fill,
                                      color: AppColors.forest,
                                    )
                                  : null,
                            ),
                            title: Text(user.displayName),
                            subtitle: Text(
                              '${user.email}\n${_rolesLabel(user.roles)}',
                            ),
                            isThreeLine: true,
                            trailing: const Icon(
                              CupertinoIcons.chevron_right,
                              size: 18,
                            ),
                            onTap: () => _showDetails(context, user),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  void _showDetails(BuildContext context, ManagedUser user) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(user.displayName),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _DetailLine(label: 'E-mail', value: user.email),
              _DetailLine(
                label: 'Téléphone',
                value: user.phoneNumber.isEmpty
                    ? 'Non renseigné'
                    : user.phoneNumber,
              ),
              _DetailLine(label: 'Rôles', value: _rolesLabel(user.roles)),
              _DetailLine(label: 'Identifiant', value: user.id),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  String _rolesLabel(Set<UserRole> roles) =>
      roles.map((role) => role.label).join(' · ');

  String _errorMessage(Object error) {
    if (error is FirebaseException) {
      return '${error.code}${error.message == null ? '' : ' : ${error.message}'}';
    }
    return error.toString();
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: SelectableText('$label : $value'),
  );
}
