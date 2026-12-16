import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../attendance/data/attendance_repository.dart';
import '../../commitments/data/commitment_repository.dart';
import '../../commitments/domain/commitment.dart';
import '../../commitments/presentation/commitment_tile.dart';
import '../data/user_action_repository.dart';
import '../domain/user_action.dart';

class ActionsPage extends ConsumerStatefulWidget {
  const ActionsPage({super.key});

  @override
  ConsumerState<ActionsPage> createState() => _ActionsPageState();
}

class _ActionsPageState extends ConsumerState<ActionsPage> {
  UserActionGroup _selected = UserActionGroup.upcoming;

  @override
  Widget build(BuildContext context) {
    final actions = ref.watch(userActionsProvider);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      Text('Mes actions', style: AppTypography.headlineLarge),
                      const SizedBox(height: AppSpacing.xs),
                      const Text(
                        'Chaque engagement compte. Retrouvez ici votre parcours.',
                        style: AppTypography.bodyMedium,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      actions.when(
                        loading: () => const LinearProgressIndicator(),
                        error: (error, _) => _InlineError(
                          message: 'Impossible de charger vos actions : $error',
                          onRetry: () => ref.invalidate(userActionsProvider),
                        ),
                        data: (items) => _ImpactSummary(actions: items),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      SegmentedButton<UserActionGroup>(
                        segments: const [
                          ButtonSegment(
                            value: UserActionGroup.upcoming,
                            label: Text('À venir'),
                          ),
                          ButtonSegment(
                            value: UserActionGroup.inProgress,
                            label: Text('En cours'),
                          ),
                          ButtonSegment(
                            value: UserActionGroup.history,
                            label: Text('Historique'),
                          ),
                        ],
                        selected: {_selected},
                        onSelectionChanged: (selection) =>
                            setState(() => _selected = selection.first),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      actions.when(
                        loading: () => const Padding(
                          padding: EdgeInsets.all(AppSpacing.xl),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                        error: (error, _) => _InlineError(
                          message: 'Une erreur est survenue : $error',
                          onRetry: () => ref.invalidate(userActionsProvider),
                        ),
                        data: (items) {
                          final selected = items
                              .where((action) => action.group == _selected)
                              .toList();
                          if (selected.isEmpty) {
                            return AppEmptyState(
                              icon: switch (_selected) {
                                UserActionGroup.upcoming =>
                                  CupertinoIcons.calendar,
                                UserActionGroup.inProgress =>
                                  CupertinoIcons.heart,
                                UserActionGroup.history => CupertinoIcons.clock,
                              },
                              title: switch (_selected) {
                                UserActionGroup.upcoming =>
                                  'Rien de prévu pour le moment',
                                UserActionGroup.inProgress =>
                                  'Aucune action en cours',
                                UserActionGroup.history =>
                                  'Votre historique est encore vide',
                              },
                              message: 'Vos engagements apparaîtront ici.',
                            );
                          }
                          return Column(
                            children: selected
                                .map(
                                  (action) => CommitmentTile(
                                    commitment: action.commitment,
                                    onCancel: _canCancel(action.commitment)
                                        ? () => _cancel(action.commitment)
                                        : null,
                                    onDetails: () => context.push(
                                      '/commitments/${action.commitment.id}',
                                    ),
                                  ),
                                )
                                .toList(),
                          );
                        },
                      ),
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

  bool _canCancel(Commitment commitment) =>
      commitment.status == CommitmentStatus.pending ||
      commitment.status == CommitmentStatus.confirmed ||
      commitment.status == CommitmentStatus.waitlisted;

  Future<void> _cancel(Commitment commitment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Annuler cet engagement ?'),
        content: const Text(
          'La place sera proposée à la prochaine personne sur liste d’attente.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Garder'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Annuler'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(commitmentRepositoryProvider).cancel(commitment.id);
    } catch (error) {
      if (mounted) _showMessage('Annulation impossible : $error');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

class _ImpactSummary extends ConsumerWidget {
  const _ImpactSummary({required this.actions});

  final List<UserAction> actions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final completedMissions = actions
        .where(
          (action) =>
              action.commitment.type == CommitmentType.volunteer &&
              action.commitment.status == CommitmentStatus.completed,
        )
        .length;
    final donations = actions
        .where((action) => action.commitment.type == CommitmentType.donation)
        .length;
    final missions = actions
        .where((action) => action.commitment.type == CommitmentType.volunteer)
        .length;
    final volunteerHours = ref.watch(volunteerHoursProvider);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.forest,
        borderRadius: BorderRadius.circular(AppRadii.lg),
      ),
      child: Row(
        children: [
          _Metric(value: '$completedMissions', label: 'missions réalisées'),
          _Metric(value: '$donations', label: 'promesses de don'),
          _Metric(value: '$missions', label: 'missions réservées'),
          volunteerHours.when(
            loading: () => const _Metric(value: '…', label: 'heures bénévoles'),
            error: (_, _) =>
                const _Metric(value: '—', label: 'heures bénévoles'),
            data: (hours) => _Metric(
              value: hours.toStringAsFixed(hours % 1 == 0 ? 0 : 1),
              label: 'heures bénévoles',
            ),
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Color(0xFFD8E9E2), fontSize: 11),
        ),
      ],
    ),
  );
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(message, style: const TextStyle(color: AppColors.error)),
      TextButton.icon(
        onPressed: onRetry,
        icon: const Icon(CupertinoIcons.refresh),
        label: const Text('Réessayer'),
      ),
    ],
  );
}
