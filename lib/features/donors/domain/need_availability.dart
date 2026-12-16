class NeedAvailability {
  const NeedAvailability({
    required this.baseQuantity,
    required this.reservedQuantity,
  });

  final double baseQuantity;
  final double reservedQuantity;

  double get availableQuantity =>
      (baseQuantity - reservedQuantity).clamp(0, double.infinity);

  static double reservedQuantityFrom(Map<String, dynamic>? balance) {
    final reserved = balance?['reservedQuantity'];
    if (reserved == null) return 0;
    if (reserved is num && reserved.isFinite && reserved >= 0) {
      return reserved.toDouble();
    }
    throw const FormatException(
      'Le total des quantités promises est invalide.',
    );
  }

  static double baseQuantityFrom(Map<String, dynamic> need) {
    final remaining = need['remainingQuantity'] ?? need['availableQuantity'];
    if (remaining is num && remaining.isFinite && remaining >= 0) {
      return remaining.toDouble();
    }

    final target = need['targetQuantity'];
    final received = need['receivedQuantity'] ?? 0;
    if (target is num &&
        received is num &&
        target.isFinite &&
        received.isFinite &&
        target >= 0 &&
        received >= 0) {
      return (target - received).clamp(0, double.infinity).toDouble();
    }

    throw const FormatException(
      'Le besoin ne contient pas de quantité disponible valide.',
    );
  }
}