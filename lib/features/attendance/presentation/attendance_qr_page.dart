import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../data/attendance_repository.dart';

class AttendanceQrPage extends ConsumerWidget {
  const AttendanceQrPage({required this.commitmentId, super.key});

  final String commitmentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final attendance = ref.watch(attendanceForCommitmentProvider(commitmentId));
    return Scaffold(
      appBar: AppBar(title: const Text('Mon QR de présence')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: attendance.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => Text(
                  'Impossible de charger votre code : $error',
                  style: const TextStyle(color: AppColors.error),
                  textAlign: TextAlign.center,
                ),
                data: (record) {
                  if (record == null) {
                    return const AppEmptyState(
                      icon: CupertinoIcons.qrcode,
                      title: 'Code de présence indisponible',
                      message:
                          'Un QR est créé dès que votre réservation est confirmée.',
                    );
                  }
                  if (record.status.name != 'expected') {
                    return AppEmptyState(
                      icon: record.status.name == 'checkedOut'
                          ? CupertinoIcons.checkmark_seal
                          : CupertinoIcons.clock,
                      title: switch (record.status.name) {
                        'checkedIn' => 'Arrivée enregistrée',
                        'checkedOut' => 'Mission terminée',
                        'absent' => 'Présence clôturée',
                        'cancelled' => 'Réservation annulée',
                        _ => 'Code déjà utilisé',
                      },
                      message:
                          'Le code QR ne peut être utilisé qu’une seule fois pour le pointage.',
                    );
                  }
                  final code = 'waqt://check-in/${record.qrToken}';
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Présentez ce code à l’arrivée',
                        style: AppTypography.headlineMedium,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      const Text(
                        'Il est personnel et ne peut être utilisé qu’une fois.',
                        style: AppTypography.bodyMedium,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(AppRadii.lg),
                          border: Border.all(color: AppColors.line),
                        ),
                        child: QrImageView(
                          data: code,
                          version: QrVersions.auto,
                          size: 260,
                          eyeStyle: const QrEyeStyle(
                            eyeShape: QrEyeShape.square,
                            color: AppColors.forest,
                          ),
                          dataModuleStyle: const QrDataModuleStyle(
                            dataModuleShape: QrDataModuleShape.square,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Référence : ${record.commitmentId.substring(0, record.commitmentId.length.clamp(0, 8)).toUpperCase()}',
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      SelectableText(
                        record.qrToken,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 11,
                        ),
                      ),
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
