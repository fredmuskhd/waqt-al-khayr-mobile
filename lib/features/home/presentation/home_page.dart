import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../auth/data/auth_providers.dart';
import '../../auth/domain/user_profile.dart';

class HomePage extends ConsumerWidget {
  const HomePage({required this.role, super.key});

  final UserRole role;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authSessionProvider).asData?.value;
    final profile = session?.profile;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(24, 18, 24, 32),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      Row(
                        children: [
                          const Icon(
                            CupertinoIcons.heart_fill,
                            color: AppColors.forest,
                          ),
                          const SizedBox(width: 9),
                          Text(
                            'waqt al khayr',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(color: AppColors.forest),
                          ),
                          const Spacer(),
                          IconButton(
                            tooltip: 'Se déconnecter',
                            onPressed: () => _signOut(context, ref),
                            icon: const Icon(CupertinoIcons.square_arrow_right),
                          ),
                        ],
                      ),
                      const SizedBox(height: 36),
                      Text(
                        _greeting(profile?.displayName),
                        style: Theme.of(context).textTheme.headlineLarge,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Chaque intention sincère ouvre une porte.',
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                      const SizedBox(height: 26),
                      Container(
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: AppColors.forest,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    role.label.toUpperCase(),
                                    style: const TextStyle(
                                      color: Color(0xFFC9E1D8),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.3,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  const Text(
                                    'Le bien grandit quand on le partage.',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 20,
                                      fontWeight: FontWeight.w700,
                                      height: 1.25,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Icon(
                              CupertinoIcons.sparkles,
                              color: AppColors.gold,
                              size: 34,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 30),
                      Text(
                        'Votre espace',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 14),
                      _FeatureCard(
                        icon: role == UserRole.volunteer
                            ? CupertinoIcons.hand_raised
                            : role == UserRole.admin
                            ? CupertinoIcons.square_grid_2x2
                            : CupertinoIcons.heart,
                        title: _featureTitle,
                        subtitle: _featureSubtitle,
                        onTap: () => context.push(
                          role == UserRole.admin ? '/admin/menu' : '/actions',
                        ),
                      ),
                      if (role == UserRole.admin) ...[
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          onPressed: () => context.push('/admin/menu'),
                          icon: const Icon(CupertinoIcons.list_bullet),
                          label: const Text('Toutes les sections de gestion'),
                        ),
                      ],
                      if (profile != null && profile.roles.length > 1) ...[
                        const SizedBox(height: 26),
                        Text(
                          'Changer d’espace',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 10),
                        ...profile.roles
                            .where((availableRole) => availableRole != role)
                            .map(
                              (availableRole) => Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: _RoleButton(role: availableRole),
                              ),
                            ),
                      ],
                    ]),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String get _featureTitle => switch (role) {
    UserRole.donor => 'Mes dons solidaires',
    UserRole.volunteer => 'Mes missions bénévoles',
    UserRole.admin => 'Espace administration',
  };

  String get _featureSubtitle => switch (role) {
    UserRole.donor => 'Retrouvez ici vos actions et votre impact.',
    UserRole.volunteer => 'Retrouvez ici vos missions et vos engagements.',
    UserRole.admin => 'Accédez aux outils de gestion de la plateforme.',
  };

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(authRepositoryProvider).signOut();
    } on FirebaseAuthException {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('La déconnexion a échoué. Réessayez.')),
        );
      }
    }
  }

  String _greeting(String? name) {
    if (name == null || name.trim().isEmpty) return 'Bienvenue';
    return 'Bonjour,\n${name.trim().split(' ').first}';
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({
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
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: const Color(0xFFE9F5EF),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(icon, color: AppColors.forest),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              const Icon(
                CupertinoIcons.chevron_right,
                color: AppColors.muted,
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoleButton extends StatelessWidget {
  const _RoleButton({required this.role});

  final UserRole role;

  @override
  Widget build(BuildContext context) {
    final path = switch (role) {
      UserRole.donor => '/donor',
      UserRole.volunteer => '/volunteer',
      UserRole.admin => '/admin',
    };
    return OutlinedButton.icon(
      onPressed: () => context.go(path),
      icon: const Icon(CupertinoIcons.arrow_right_arrow_left),
      label: Text('Ouvrir l’espace ${role.label.toLowerCase()}'),
    );
  }
}
