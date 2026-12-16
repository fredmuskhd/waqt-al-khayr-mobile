import 'package:flutter/cupertino.dart';

import '../theme/app_theme.dart';

class AppLoader extends StatelessWidget {
  const AppLoader({this.label, super.key});

  final String? label;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CupertinoActivityIndicator(radius: 14, color: AppColors.forest),
          if (label != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(label!, style: AppTypography.bodyMedium),
          ],
        ],
      ),
    );
  }
}
