import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../auth/data/auth_providers.dart';
import '../data/badge_repository.dart';
import '../domain/badge.dart';

class SolidarityPassportPage extends ConsumerWidget {
  const SolidarityPassportPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authSessionProvider).asData?.value;
    final userId = session?.user?.uid;
    if (userId == null) {
      return const Scaffold(
        body: Center(
          child: Text('Connectez-vous pour consulter votre passeport.'),
        ),
      );
    }
    final isAdmin = session?.hasAdminClaim ?? false;
    final passport = ref.watch(
      solidarityPassportProvider((userId: userId, isAdmin: isAdmin)),
    );
    return Scaffold(
      appBar: AppBar(
        title: const Text('Passeport solidaire'),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: () => ref.invalidate(
              solidarityPassportProvider((userId: userId, isAdmin: isAdmin)),
            ),
            icon: const Icon(CupertinoIcons.refresh),
          ),
        ],
      ),
      body: passport.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Le passeport solidaire ne peut pas être chargé.'),
                Text('$error', textAlign: TextAlign.center),
                TextButton(
                  onPressed: () => ref.invalidate(
                    solidarityPassportProvider((
                      userId: userId,
                      isAdmin: isAdmin,
                    )),
                  ),
                  child: const Text('Réessayer'),
                ),
              ],
            ),
          ),
        ),
        data: (value) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                Card(
                  color: AppColors.forest,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Row(
                      children: [
                        const Icon(
                          CupertinoIcons.rosette,
                          size: 44,
                          color: AppColors.gold,
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Votre impact',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                '${value.totalActions} actions · ${value.totalPoints} points',
                                style: const TextStyle(
                                  color: Color(0xFFD8EAE2),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Badges',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                for (final badge in value.badges) _BadgeCard(progress: badge),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BadgeCard extends StatelessWidget {
  const _BadgeCard({required this.progress});

  final PassportProgress progress;

  @override
  Widget build(BuildContext context) {
    final badge = progress.definition;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: progress.isEarned
                    ? const Color(0xFFFFF2D9)
                    : const Color(0xFFF0F1EF),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(
                progress.isEarned
                    ? CupertinoIcons.rosette
                    : CupertinoIcons.lock,
                color: progress.isEarned ? AppColors.gold : AppColors.muted,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    badge.title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    badge.description,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  LinearProgressIndicator(
                    value: progress.progress / badge.threshold,
                    color: progress.isEarned
                        ? AppColors.gold
                        : AppColors.forest,
                    backgroundColor: AppColors.line,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    progress.isEarned
                        ? 'Obtenu${progress.earnedAt == null ? '' : ' le ${_date(progress.earnedAt!)}'}'
                        : '${progress.progress}/${badge.threshold} ${badge.actionLabel}',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _date(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
