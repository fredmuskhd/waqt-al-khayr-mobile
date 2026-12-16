import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/theme/app_theme.dart';
import '../data/attendance_repository.dart';

class AttendanceScannerPage extends ConsumerStatefulWidget {
  const AttendanceScannerPage({super.key});

  @override
  ConsumerState<AttendanceScannerPage> createState() =>
      _AttendanceScannerPageState();
}

class _AttendanceScannerPageState extends ConsumerState<AttendanceScannerPage> {
  final MobileScannerController _controller = MobileScannerController();
  final TextEditingController _manualCodeController = TextEditingController();
  bool _processing = false;

  @override
  void dispose() {
    _controller.dispose();
    _manualCodeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scanner les présences'),
        actions: _supportsCamera
            ? [
                IconButton(
                  tooltip: 'Changer de caméra',
                  onPressed: () => _controller.switchCamera(),
                  icon: const Icon(CupertinoIcons.camera_rotate),
                ),
                IconButton(
                  tooltip: 'Lampe',
                  onPressed: () => _controller.toggleTorch(),
                  icon: const Icon(CupertinoIcons.bolt),
                ),
              ]
            : null,
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (_supportsCamera)
            MobileScanner(
              controller: _controller,
              onDetect: _onDetect,
              errorBuilder: (context, error) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        CupertinoIcons.camera,
                        size: 42,
                        color: AppColors.muted,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        error.errorCode.message,
                        textAlign: TextAlign.center,
                        style: AppTypography.bodyMedium,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      const Text(
                        'Autorisez l’accès à la caméra dans les réglages de votre appareil.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        CupertinoIcons.qrcode_viewfinder,
                        size: 44,
                        color: AppColors.forest,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      const Text(
                        'Le scan caméra n’est pas disponible sur cet appareil. Saisissez le code affiché sous le QR.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextField(
                        controller: _manualCodeController,
                        decoration: const InputDecoration(
                          labelText: 'Code de présence',
                        ),
                        textInputAction: TextInputAction.done,
                        onSubmitted: _processCode,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      FilledButton.icon(
                        onPressed: _processing
                            ? null
                            : () => _processCode(_manualCodeController.text),
                        icon: const Icon(CupertinoIcons.checkmark),
                        label: const Text('Valider le code'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (_supportsCamera)
            IgnorePointer(
              child: Center(
                child: Container(
                  width: 260,
                  height: 260,
                  decoration: BoxDecoration(
                    border: Border.all(color: AppColors.gold, width: 3),
                    borderRadius: BorderRadius.circular(26),
                  ),
                ),
              ),
            ),
          if (_supportsCamera)
            Positioned(
              left: 24,
              right: 24,
              bottom: 40,
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.ink.withValues(alpha: .88),
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
                child: Text(
                  _processing
                      ? 'Vérification du code…'
                      : 'Placez le QR de la personne dans le cadre',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_processing) return;
    final value = capture.barcodes
        .map((barcode) => barcode.rawValue)
        .whereType<String>()
        .firstWhere((value) => value.isNotEmpty, orElse: () => '');
    if (value.isEmpty) return;
    await _processCode(value);
  }

  Future<void> _processCode(String value) async {
    if (_processing || value.trim().isEmpty) return;
    setState(() => _processing = true);
    if (_supportsCamera) await _controller.stop();
    try {
      await ref.read(attendanceRepositoryProvider).checkInByToken(value);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Arrivée enregistrée avec succès.')),
        );
        Navigator.of(context).pop();
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Pointage impossible : $error')));
      setState(() => _processing = false);
      if (_supportsCamera) await _controller.start();
    }
  }

  bool get _supportsCamera =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS;
}
