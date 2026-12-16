import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../commitments/domain/commitment.dart';
import '../../volunteer_slots/data/volunteer_slot_repository.dart';
import '../../volunteer_slots/domain/volunteer_slot.dart';
import '../data/volunteer_repository.dart';

class VolunteerSlotDetailsPage extends ConsumerWidget {
  const VolunteerSlotDetailsPage({required this.slotId, super.key});

  final String slotId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: StreamBuilder<VolunteerSlot?>(
              stream: ref
                  .watch(volunteerSlotRepositoryProvider)
                  .watchById(slotId),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _Message(
                    message:
                        'Impossible de charger cette mission : ${snapshot.error}',
                    onBack: () => context.pop(),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final slot = snapshot.data;
                if (slot == null) {
                  return _Message(
                    message: 'Cette mission n’existe plus.',
                    onBack: () => context.pop(),
                  );
                }
                return _DetailsContent(slot: slot);
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailsContent extends ConsumerWidget {
  const _DetailsContent({required this.slot});

  final VolunteerSlot slot;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final full = slot.availablePlaces == 0;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Retour',
              onPressed: () => context.pop(),
              icon: const Icon(CupertinoIcons.back),
            ),
            Expanded(
              child: Text(
                'Détails de la mission',
                style: AppTypography.headlineMedium,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(slot.title, style: AppTypography.headlineMedium),
                const SizedBox(height: AppSpacing.xs),
                Text(slot.campaignTitle, style: AppTypography.bodyMedium),
                if (slot.description?.isNotEmpty == true) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text(slot.description!, style: AppTypography.bodyMedium),
                ],
                const Divider(height: AppSpacing.lg),
                _InfoLine(
                  icon: CupertinoIcons.calendar,
                  label: 'Début',
                  value: _formatDateTime(slot.startsAt),
                ),
                _InfoLine(
                  icon: CupertinoIcons.time,
                  label: 'Fin',
                  value: _formatDateTime(slot.endsAt),
                ),
                _InfoLine(
                  icon: CupertinoIcons.location,
                  label: 'Lieu',
                  value:
                      slot.locationName ?? 'Lieu communiqué après inscription',
                ),
                _InfoLine(
                  icon: CupertinoIcons.person_2,
                  label: 'Places',
                  value:
                      '${slot.availablePlaces} disponibles sur ${slot.capacity}',
                ),
                if (slot.requiredSkills.isNotEmpty)
                  _InfoLine(
                    icon: CupertinoIcons.star,
                    label: 'Compétences',
                    value: slot.requiredSkills.join(', '),
                  ),
                const SizedBox(height: AppSpacing.md),
                if (slot.isOpen)
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => _join(context, ref),
                      icon: Icon(
                        full
                            ? CupertinoIcons.text_badge_plus
                            : CupertinoIcons.add,
                      ),
                      label: Text(
                        full
                            ? 'Rejoindre la liste d’attente'
                            : 'Réserver ma place',
                      ),
                    ),
                  )
                else
                  const AppEmptyState(
                    icon: CupertinoIcons.calendar_badge_minus,
                    title: 'Inscriptions fermées',
                    message: 'Cette mission n’accepte plus de réservations.',
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _join(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmer la réservation ?'),
        content: Text(
          '${slot.title}\n${_formatDateTime(slot.startsAt)} · '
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
    if (confirmed != true) return;
    try {
      final status = await ref
          .read(volunteerRepositoryProvider)
          .joinMission(slotId: slot.id);
      if (context.mounted) {
        final message = status == CommitmentStatus.confirmed
            ? 'Votre place est réservée. Votre QR est disponible dans Mes actions.'
            : 'Le créneau est complet : vous êtes ajouté à la liste d’attente.';
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Réservation impossible : $error')),
        );
      }
    }
  }

  static String _formatDateTime(DateTime value) {
    final date = value.toLocal();
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year} à '
        '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      children: [
        Icon(icon, size: 18, color: AppColors.forest),
        const SizedBox(width: AppSpacing.sm),
        SizedBox(
          width: 100,
          child: Text(label, style: AppTypography.bodyMedium),
        ),
        Expanded(child: Text(value, style: AppTypography.bodyMedium)),
      ],
    ),
  );
}

class _Message extends StatelessWidget {
  const _Message({required this.message, required this.onBack});

  final String message;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: AppSpacing.md),
          TextButton.icon(
            onPressed: onBack,
            icon: const Icon(CupertinoIcons.back),
            label: const Text('Retour'),
          ),
        ],
      ),
    ),
  );
}
