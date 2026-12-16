import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../domain/services/need_validator.dart';

/// Champ « unité » avec suggestions (kg, L, unités…).
class UnitField extends StatelessWidget {
  const UnitField({
    super.key,
    required this.controller,
    this.errorText,
    this.validator,
  });

  final TextEditingController controller;
  final String? errorText;

  /// Pour une utilisation dans un `Form`.
  final FormFieldValidator<String>? validator;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      validator: validator,
      decoration: InputDecoration(
        labelText: 'Unité *',
        errorText: errorText,
        suffixIcon: PopupMenuButton<String>(
          tooltip: 'Unités courantes',
          icon: const Icon(CupertinoIcons.chevron_down, size: 16),
          onSelected: (u) => controller.text = u,
          itemBuilder: (context) => [
            for (final u in NeedValidator.commonUnits)
              PopupMenuItem(value: u, child: Text(u)),
          ],
        ),
      ),
    );
  }
}
