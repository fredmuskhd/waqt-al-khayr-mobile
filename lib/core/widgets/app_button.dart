import 'package:flutter/material.dart';



class AppButton extends StatelessWidget {
  const AppButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.outlined = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final enabledCallback = isLoading ? null : onPressed;
    final Widget content = isLoading
        ? const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Text(label);

    if (outlined) {
      if (icon == null || isLoading) {
        return OutlinedButton(onPressed: enabledCallback, child: content);
      }
      return OutlinedButton.icon(
        onPressed: enabledCallback,
        icon: Icon(icon),
        label: content,
      );
    }

    if (icon != null && !isLoading) {
      return FilledButton.icon(
        onPressed: enabledCallback,
        icon: Icon(icon),
        label: content,
      );
    }

    return FilledButton(onPressed: enabledCallback, child: content);
  }
}
