import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../auth/data/auth_providers.dart';
import '../domain/commitment.dart';

class CommitmentTile extends StatelessWidget {
  const CommitmentTile({
    required this.commitment,
    this.onCancel,
    this.onUpdateStatus,
    this.onAttendance,
    this.onDetails,
    this.showQrCode = true,
    super.key,
  });

  final Commitment commitment;
  final VoidCallback? onCancel;
  final ValueChanged<CommitmentStatus>? onUpdateStatus;
  final VoidCallback? onAttendance;
  final VoidCallback? onDetails;
  final bool showQrCode;

  @override
  Widget build(BuildContext context) {
    final isVolunteer = commitment.type == CommitmentType.volunteer;
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: isVolunteer
                        ? const Color(0xFFE9F5EF)
                        : const Color(0xFFFFF5E5),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    isVolunteer
                        ? CupertinoIcons.hand_raised
                        : CupertinoIcons.heart,
                    color: isVolunteer ? AppColors.forest : AppColors.gold,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        commitment.campaignTitle,
                        style: AppTypography.titleLarge.copyWith(fontSize: 16),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        isVolunteer
                            ? commitment.slotTitle ?? 'Mission bénévole'
                            : '${commitment.needTitle ?? 'Contribution'}'
                                  '${commitment.quantity == null ? '' : ' · ${_formatQuantity(commitment.quantity!)} ${commitment.unit ?? ''}'}',
                        style: AppTypography.bodyMedium,
                      ),
                      if (onUpdateStatus != null || onAttendance != null)
                        Text(
                          'Par ${commitment.userName}',
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),
                _StatusBadge(status: commitment.status),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Créé le ${_formatDate(commitment.createdAt)}',
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
            if (isVolunteer &&
                (commitment.slotStartsAt != null ||
                    commitment.locationName != null)) ...[
              const SizedBox(height: 4),
              Text(
                [
                  if (commitment.slotStartsAt != null)
                    '${_formatDateTime(commitment.slotStartsAt!)}'
                        '${commitment.slotEndsAt == null ? '' : ' – ${_formatDateTime(commitment.slotEndsAt!)}'}',
                  if (commitment.locationName?.isNotEmpty == true)
                    commitment.locationName!,
                ].join(' · '),
                style: const TextStyle(color: AppColors.muted, fontSize: 12),
              ),
            ],
            if (!isVolunteer && commitment.needId != null)
              _ReceivedQuantitySummary(needId: commitment.needId!),
            if (showQrCode &&
                isVolunteer &&
                commitment.status == CommitmentStatus.confirmed) ...[
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton.icon(
                onPressed: () =>
                    context.push('/attendance/qr/${commitment.id}'),
                icon: const Icon(CupertinoIcons.qrcode),
                label: const Text('Mon QR de présence'),
              ),
            ],
            if (onCancel != null ||
                onUpdateStatus != null ||
                onAttendance != null ||
                onDetails != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  if (onCancel != null)
                    OutlinedButton.icon(
                      onPressed: onCancel,
                      icon: const Icon(CupertinoIcons.xmark),
                      label: const Text('Annuler'),
                    ),
                  if (onAttendance != null)
                    OutlinedButton.icon(
                      onPressed: onAttendance,
                      icon: const Icon(CupertinoIcons.person_crop_circle),
                      label: const Text('Présence'),
                    ),
                  if (onUpdateStatus != null)
                    ..._actionsFor(commitment).map(
                      (status) => OutlinedButton(
                        onPressed: () => onUpdateStatus!(status),
                        child: Text(_actionLabel(status)),
                      ),
                    ),
                  if (onDetails != null)
                      OutlinedButton.icon(
                        onPressed: onDetails,
                        icon: const Icon(CupertinoIcons.info_circle),
                        label: const Text('Détails'),
                      ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  static List<CommitmentStatus> _actionsFor(Commitment commitment) =>
      switch (commitment.status) {
        CommitmentStatus.pending => [
          CommitmentStatus.confirmed,
          CommitmentStatus.rejected,
        ],
        CommitmentStatus.confirmed => [
          if (commitment.type == CommitmentType.donation)
            CommitmentStatus.completed,
          CommitmentStatus.cancelled,
          if (commitment.type == CommitmentType.volunteer)
            CommitmentStatus.noShow,
        ],
        CommitmentStatus.waitlisted => [
          CommitmentStatus.rejected,
          CommitmentStatus.cancelled,
        ],
        _ => const [],
      };

  String _actionLabel(CommitmentStatus status) => switch (status) {
    CommitmentStatus.confirmed => 'Confirmer',
    CommitmentStatus.rejected => 'Refuser',
    CommitmentStatus.completed => 'Terminer',
    CommitmentStatus.noShow => 'Absent',
    CommitmentStatus.cancelled => 'Annuler',
    _ => status.label,
  };

  static String _formatDate(DateTime date) {
    final local = date.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/${local.year}';
  }

  static String _formatDateTime(DateTime date) {
    final local = date.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/${local.year} '
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }

  static String _formatQuantity(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toString();
}

class _ReceivedQuantitySummary extends ConsumerWidget {
  const _ReceivedQuantitySummary({required this.needId});

  final String needId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return StreamBuilder(
      stream: ref.watch(firestoreProvider).collection('needs').doc(needId).snapshots(),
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
        if (amount == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            'Reçu : ${CommitmentTile._formatQuantity(amount)} · suivi du stock',
            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),
        );
      },
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final CommitmentStatus status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      CommitmentStatus.confirmed ||
      CommitmentStatus.completed => AppColors.forest,
      CommitmentStatus.pending || CommitmentStatus.waitlisted => AppColors.gold,
      CommitmentStatus.cancelled ||
      CommitmentStatus.rejected ||
      CommitmentStatus.noShow => AppColors.error,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
