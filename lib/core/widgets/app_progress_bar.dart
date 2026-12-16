import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class AppProgressBar extends StatelessWidget {
  const AppProgressBar({
    required this.value,
    this.label,
    this.valueLabel,
    super.key,
  });

  final double value;
  final String? label;
  final String? valueLabel;

  @override
  Widget build(BuildContext context) {
    final progress = value.clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (label != null || valueLabel != null)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Row(
              children: [
                if (label != null)
                  Expanded(
                    child: Text(label!, style: AppTypography.bodyMedium),
                  ),
                if (valueLabel != null)
                  Text(valueLabel!, style: AppTypography.titleLarge),
              ],
            ),
          ),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadii.sm),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 8,
            backgroundColor: AppColors.line,
            color: AppColors.green,
          ),
        ),
      ],
    );
  }
}
