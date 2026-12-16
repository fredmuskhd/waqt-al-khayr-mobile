/// Erreur métier dont le message (en français) peut être affiché tel quel.
class DomainException implements Exception {
  const DomainException(this.message);

  final String message;

  @override
  String toString() => message;
}
