import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../data/attendance_repository.dart';

class AttendancePage extends ConsumerWidget {
  const AttendancePage({required this.commitmentId, super.key});

  final String commitmentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final record = ref.watch(attendanceForCommitmentProvider(commitmentId));
    return Scaffold(
      appBar: AppBar(title: const Text('Détail de présence')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: record.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => Text(
                  'Impossible de charger la présence : $error',
                  style: const TextStyle(color: AppColors.error),
                ),
                data: (attendance) {
                  if (attendance == null) {
                    return const Center(
                      child: Text('Aucun pointage pour cet engagement.'),
                    );
                  }
                  final status = switch (attendance.status.name) {
                    'expected' => 'En attente',
                    'checkedIn' => 'Arrivée enregistrée',
                    'checkedOut' => 'Mission terminée',
                    'absent' => 'Absent',
                    'cancelled' => 'Engagement annulé',
                    _ => 'Inconnu',
                  };
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        CupertinoIcons.person_crop_circle,
                        color: AppColors.forest,
                        size: 54,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(status, style: AppTypography.headlineMedium),
                      const SizedBox(height: AppSpacing.lg),
                      if (attendance.checkInAt != null)
                        _TimestampRow(
                          label: 'Arrivée',
                          value: attendance.checkInAt!,
                        ),
                      if (attendance.checkOutAt != null)
                        _TimestampRow(
                          label: 'Départ',
                          value: attendance.checkOutAt!,
                        ),
                      if (attendance.volunteerHours > 0)
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.md),
                          child: Text(
                            '${attendance.volunteerHours.toStringAsFixed(1)} h de bénévolat',
                            style: AppTypography.titleLarge,
                          ),
                        ),
                      if (attendance.status.name == 'checkedIn') ...[
                        const SizedBox(height: AppSpacing.lg),
                        FilledButton.icon(
                          onPressed: () async {
                            try {
                              final hours = await ref
                                  .read(attendanceRepositoryProvider)
                                  .checkOut(commitmentId);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Départ enregistré · ${hours.toStringAsFixed(1)} h',
                                    ),
                                  ),
                                );
                              }
                            } catch (error) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Action impossible : $error'),
                                  ),
                                );
                              }
                            }
                          },
                          icon: const Icon(CupertinoIcons.checkmark_alt),
                          label: const Text('Enregistrer le départ'),
                        ),
                      ],
                      if (attendance.status.name == 'expected') ...[
                        const SizedBox(height: AppSpacing.lg),
                        OutlinedButton.icon(
                          onPressed: () async {
                            try {
                              await ref
                                  .read(attendanceRepositoryProvider)
                                  .markAbsent(commitmentId);
                            } catch (error) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Action impossible : $error'),
                                  ),
                                );
                              }
                            }
                          },
                          icon: const Icon(CupertinoIcons.xmark_circle),
                          label: const Text('Marquer absent'),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TimestampRow extends StatelessWidget {
  const _TimestampRow({required this.label, required this.value});

  final String label;
  final DateTime value;

  @override
  Widget build(BuildContext context) {
    final date = value.toLocal();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          Expanded(child: Text(label, style: AppTypography.bodyMedium)),
          Text(
            '${date.day.toString().padLeft(2, '0')}/'
            '${date.month.toString().padLeft(2, '0')}/${date.year} '
            '${date.hour.toString().padLeft(2, '0')}:'
            '${date.minute.toString().padLeft(2, '0')}',
            style: AppTypography.titleLarge.copyWith(fontSize: 15),
          ),
        ],
      ),
    );
  }
}
