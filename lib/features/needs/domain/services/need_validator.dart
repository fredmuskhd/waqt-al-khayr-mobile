/// Validation des champs d'un besoin (formulaire admin).
abstract final class NeedValidator {
  static const commonUnits = [
    'unités',
    'kg',
    'L',
    'paniers',
    'pièces',
    'cartons',
    'personnes',
    'MAD',
  ];

  /// Accepte « 12,5 » comme « 12.5 ».
  static double? parseQuantity(String? raw) {
    if (raw == null) return null;
    return double.tryParse(raw.trim().replaceAll(',', '.').replaceAll(' ', ''));
  }

  static String? name(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Le nom du besoin est obligatoire.';
    if (v.length > 80) return '80 caractères maximum.';
    return null;
  }

  static String? target(String? value) {
    final q = parseQuantity(value);
    if (value == null || value.trim().isEmpty) {
      return 'La quantité cible est obligatoire.';
    }
    if (q == null || q.isNaN || q.isInfinite) return 'Nombre invalide.';
    if (q <= 0) return 'La quantité cible doit être supérieure à 0.';
    if (q > 1e9) return 'Quantité trop grande.';
    return null;
  }

  static String? unit(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return "L'unité est obligatoire (ex. kg, L, unités).";
    if (v.length > 20) return '20 caractères maximum.';
    return null;
  }
}
