import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../volunteer_slots/data/volunteer_slot_repository.dart';
import '../../volunteer_slots/domain/volunteer_slot.dart';
import '../data/volunteer_repository.dart';

class VolunteersPage extends ConsumerWidget {
  const VolunteersPage({this.campaignId, super.key});

  final String? campaignId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final slots = campaignId == null
        ? ref.watch(openVolunteerSlotsProvider)
        : ref.watch(openVolunteerSlotsForCampaignProvider(campaignId!));
    final slotsProvider = campaignId == null
        ? openVolunteerSlotsProvider
        : openVolunteerSlotsForCampaignProvider(campaignId!);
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
                      Text(
                        'Donner de son temps',
                        style: AppTypography.headlineLarge,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      const Text(
                        'Choisissez une mission qui vous ressemble. Si elle est complète, vous pouvez rejoindre la liste d’attente.',
                        style: AppTypography.bodyMedium,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      slots.when(
                        loading: () => const Center(
                          child: Padding(
                            padding: EdgeInsets.all(AppSpacing.xl),
                            child: CircularProgressIndicator(),
                          ),
                        ),
                        error: (error, _) => Column(
                          children: [
                            Text(
                              'Impossible de charger les missions : $error',
                              style: const TextStyle(color: AppColors.error),
                            ),
                            TextButton.icon(
                              onPressed: () =>
                                  ref.invalidate(slotsProvider),
                              icon: const Icon(CupertinoIcons.refresh),
                              label: const Text('Réessayer'),
                            ),
                          ],
                        ),
                        data: (items) {
                          if (items.isEmpty) {
                            return AppEmptyState(
                              icon: CupertinoIcons.hand_raised,
                              title: campaignId == null
                                  ? 'Aucune mission disponible'
                                  : 'Aucune mission pour cette campagne',
                              message:
                                  'Les prochaines missions de bénévolat apparaîtront ici.',
                            );
                          }
                          return Column(
                            children: items
                                .map(
                                  (slot) => _VolunteerSlotCard(
                                    slot: slot,
                                    onJoin: () => _join(context, ref, slot),
                                    onDetails: () => context.push(
                                      '/volunteer/missions/${slot.id}',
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

  Future<void> _join(
    BuildContext context,
    WidgetRef ref,
    VolunteerSlot slot,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Rejoindre cette mission ?'),
        content: Text(
          '${slot.title}\n${_formatDate(slot.startsAt)} · '
          '${slot.locationName ?? slot.campaignTitle}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Retour'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirmer'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      final status = await ref
          .read(volunteerRepositoryProvider)
          .joinMission(
            slotId: slot.id,
          );
      if (context.mounted) {
        final message = status.name == 'confirmed'
            ? 'Votre place est réservée. Votre QR de présence est disponible dans Mes actions.'
            : 'Le créneau est complet : vous êtes ajouté à la liste d’attente.';
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Inscription impossible : $error')),
        );
      }
    }
  }

  static String _formatDate(DateTime date) {
    final local = date.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/${local.year} '
        'à ${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }
}

class _VolunteerSlotCard extends StatelessWidget {
  const _VolunteerSlotCard({
    required this.slot,
    required this.onJoin,
    required this.onDetails,
  });

  final VolunteerSlot slot;
  final VoidCallback onJoin;
  final VoidCallback onDetails;

  @override
  Widget build(BuildContext context) {
    final full = slot.availablePlaces == 0;
    final progress = (slot.reservedCount / slot.capacity).clamp(0.0, 1.0);
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  CupertinoIcons.hand_raised_fill,
                  color: AppColors.forest,
                  size: 25,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(slot.title, style: AppTypography.titleLarge),
                      Text(slot.campaignTitle, style: AppTypography.bodyMedium),
                    ],
                  ),
                ),
                if (full)
                  const Chip(
                    label: Text('Complet'),
                    avatar: Icon(CupertinoIcons.clock, size: 16),
                  ),
              ],
            ),
            if (slot.description?.isNotEmpty == true) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(slot.description!, style: AppTypography.bodyMedium),
            ],
            const SizedBox(height: AppSpacing.md),
            _InfoLine(
              icon: CupertinoIcons.calendar,
              text:
                  '${VolunteersPage._formatDate(slot.startsAt)} – '
                  '${VolunteersPage._formatDate(slot.endsAt)}',
            ),
            const SizedBox(height: AppSpacing.xs),
            _InfoLine(
              icon: CupertinoIcons.location,
              text: slot.locationName ?? 'Lieu communiqué après inscription',
            ),
            const SizedBox(height: AppSpacing.md),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 7,
                backgroundColor: AppColors.line,
                color: full ? AppColors.gold : AppColors.green,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              full
                  ? 'Liste d’attente ouverte'
                  : '${slot.availablePlaces} place(s) restante(s)',
              style: AppTypography.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: onDetails,
                icon: const Icon(CupertinoIcons.info_circle),
                label: const Text('Détails de la mission'),
              ),
            ),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onJoin,
                icon: Icon(
                  full ? CupertinoIcons.text_badge_plus : CupertinoIcons.add,
                ),
                label: Text(
                  full ? 'Rejoindre la liste d’attente' : 'Réserver ma place',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 16, color: AppColors.muted),
      const SizedBox(width: AppSpacing.sm),
      Expanded(child: Text(text, style: AppTypography.bodyMedium)),
    ],
  );
}
