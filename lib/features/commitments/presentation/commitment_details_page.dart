import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../attendance/data/attendance_repository.dart';
import '../../auth/data/auth_providers.dart';
import '../data/commitment_repository.dart';
import '../domain/commitment.dart';
import 'commitment_tile.dart';

class CommitmentDetailsPage extends ConsumerWidget {
  const CommitmentDetailsPage({
    required this.commitmentId,
    this.isAdmin = false,
    super.key,
  });

  final String commitmentId;
  final bool isAdmin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final commitment = ref.watch(commitmentByIdProvider(commitmentId));
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: commitment.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => _Message(
                message: 'Impossible de charger cet engagement : $error',
                onBack: () => context.pop(),
              ),
              data: (item) => item == null
                  ? _Message(
                      message: 'Cet engagement est introuvable.',
                      onBack: () => context.pop(),
                    )
                  : _DetailsContent(
                      commitment: item,
                      isAdmin: isAdmin,
                      onChanged: () => ref.invalidate(
                        commitmentByIdProvider(commitmentId),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailsContent extends ConsumerWidget {
  const _DetailsContent({
    required this.commitment,
    required this.isAdmin,
    required this.onChanged,
  });

  final Commitment commitment;
  final bool isAdmin;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isVolunteer = commitment.type == CommitmentType.volunteer;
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
                'Détails de l’engagement',
                style: AppTypography.headlineMedium,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        CommitmentTile(
          commitment: commitment,
          showQrCode: !isAdmin,
          onCancel: !isAdmin && _canCancel(commitment.status)
              ? () => _cancel(context, ref)
              : null,
          onUpdateStatus: isAdmin
              ? (status) => _updateStatus(context, ref, status)
              : null,
          onAttendance:
              isAdmin &&
                  isVolunteer &&
                  commitment.status == CommitmentStatus.confirmed
              ? () => context.push('/admin/attendance/${commitment.id}')
              : null,
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Informations', style: AppTypography.titleLarge),
                const SizedBox(height: AppSpacing.sm),
                _DetailLine(
                  label: 'Référence',
                  value: commitment.id,
                  icon: CupertinoIcons.number,
                ),
                _DetailLine(
                  label: 'Campagne',
                  value: commitment.campaignTitle,
                  icon: CupertinoIcons.heart,
                ),
                _DetailLine(
                  label: 'Créé le',
                  value: _formatDateTime(commitment.createdAt),
                  icon: CupertinoIcons.time,
                ),
                if (isVolunteer) ...[
                  _DetailLine(
                    label: 'Mission',
                    value: commitment.slotTitle ?? 'Mission bénévole',
                    icon: CupertinoIcons.hand_raised,
                  ),
                  if (commitment.slotStartsAt != null)
                    _DetailLine(
                      label: 'Début',
                      value: _formatDateTime(commitment.slotStartsAt!),
                      icon: CupertinoIcons.calendar,
                    ),
                  if (commitment.slotEndsAt != null)
                    _DetailLine(
                      label: 'Fin',
                      value: _formatDateTime(commitment.slotEndsAt!),
                      icon: CupertinoIcons.time,
                    ),
                  if (commitment.locationName?.isNotEmpty == true)
                    _DetailLine(
                      label: 'Lieu',
                      value: commitment.locationName!,
                      icon: CupertinoIcons.location,
                    ),
                  if (commitment.requiredSkills.isNotEmpty)
                    _DetailLine(
                      label: 'Compétences',
                      value: commitment.requiredSkills.join(', '),
                      icon: CupertinoIcons.star,
                    ),
                ] else ...[
                  _DetailLine(
                    label: 'Besoin',
                    value: commitment.needTitle ?? 'Contribution',
                    icon: CupertinoIcons.cube_box,
                  ),
                  if (commitment.quantity != null)
                    _DetailLine(
                      label: 'Quantité promise',
                      value:
                          '${_formatQuantity(commitment.quantity!)} ${commitment.unit ?? ''}',
                      icon: CupertinoIcons.archivebox,
                    ),
                  if (commitment.needId != null)
                    _ReceivedQuantity(needId: commitment.needId!),
                ],
                if (commitment.updatedAt != null)
                  _DetailLine(
                    label: 'Dernière mise à jour',
                    value: _formatDateTime(commitment.updatedAt!),
                    icon: CupertinoIcons.refresh,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Annuler cet engagement ?'),
        content: const Text(
          'Cette action sera conservée dans votre historique.',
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
      onChanged();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Engagement annulé.')),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Annulation impossible : $error')),
        );
      }
    }
  }

  Future<void> _updateStatus(
    BuildContext context,
    WidgetRef ref,
    CommitmentStatus status,
  ) async {
    try {
      if (status == CommitmentStatus.cancelled &&
          commitment.type == CommitmentType.volunteer) {
        await ref
            .read(commitmentRepositoryProvider)
            .cancelAsAdmin(commitment.id);
      } else if (status == CommitmentStatus.rejected &&
          commitment.type == CommitmentType.volunteer) {
        await ref
            .read(commitmentRepositoryProvider)
            .rejectAsAdmin(commitment.id);
      } else if (status == CommitmentStatus.noShow) {
        await ref.read(attendanceRepositoryProvider).markAbsent(commitment.id);
      } else {
        await ref
            .read(commitmentRepositoryProvider)
            .updateStatus(commitment.id, status);
      }
      onChanged();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Statut mis à jour : ${status.label}.')),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Mise à jour impossible : $error')),
        );
      }
    }
  }

  static bool _canCancel(CommitmentStatus status) =>
      status == CommitmentStatus.pending ||
      status == CommitmentStatus.confirmed ||
      status == CommitmentStatus.waitlisted;

  static String _formatDateTime(DateTime value) {
    final date = value.toLocal();
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year} à '
        '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
  }

  static String _formatQuantity(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toString();
}

class _ReceivedQuantity extends ConsumerWidget {
  const _ReceivedQuantity({required this.needId});

  final String needId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final firestore = ref.watch(firestoreProvider);
    return StreamBuilder(
      stream: firestore.collection('needs').doc(needId).snapshots(),
      builder: (context, snapshot) {
        final data = snapshot.data?.data();
        final received = data?['receivedQuantity'];
        final target = data?['targetQuantity'];
        final remaining = data?['remainingQuantity'];
        final amount = received is num
            ? received.toDouble()
            : target is num && remaining is num
            ? (target - remaining).clamp(0, double.infinity).toDouble()
            : null;
        if (snapshot.hasError) {
          return const _DetailLine(
            label: 'Réception physique',
            value: 'Indisponible',
            icon: CupertinoIcons.cube_box,
          );
        }
        return _DetailLine(
          label: 'Réception physique',
          value: amount == null
              ? 'Suivie dans le module de stock'
              : '${_DetailsContent._formatQuantity(amount)} (suivi de stock)',
          icon: CupertinoIcons.cube_box,
        );
      },
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.forest),
        const SizedBox(width: AppSpacing.sm),
        SizedBox(
          width: 145,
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