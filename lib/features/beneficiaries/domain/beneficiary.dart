
import '../../../../core/utils/firestore_codec.dart';

enum BeneficiaryKind {
  person('person', 'Personne'),
  family('family', 'Famille');

  const BeneficiaryKind(this.value, this.label);

  final String value;
  final String label;

  static BeneficiaryKind fromValue(Object? value) =>
      BeneficiaryKind.values.firstWhere(
        (kind) => kind.value == value,
        orElse: () => throw const FormatException(
          'Le type de bénéficiaire enregistré est inconnu.',
        ),
      );
}

class Beneficiary {
  const Beneficiary({
    required this.id,
    required this.name,
    required this.kind,
    required this.householdSize,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final BeneficiaryKind kind;
  final int householdSize;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory Beneficiary.fromMap(String id, Map<String, dynamic> data) {
    final name = data['name'];
    final householdSize = data['householdSize'];
    final isActive = data['isActive'];
    if (name is! String ||
        name.trim().isEmpty ||
        householdSize is! int ||
        householdSize < 1 ||
        householdSize > 50 ||
        isActive is! bool) {
      throw const FormatException(
        'Les informations du bénéficiaire sont invalides.',
      );
    }

    final kind = BeneficiaryKind.fromValue(data['kind']);
    if (kind == BeneficiaryKind.person && householdSize != 1) {
      throw const FormatException(
        'Une fiche personne doit représenter une seule personne.',
      );
    }

    final createdAt = readDate(data['createdAt']);
    final updatedAt = readDate(data['updatedAt']);
    if (createdAt == null || updatedAt == null) {
      throw const FormatException(
        'Les dates du bénéficiaire sont invalides.',
      );
    }
    return Beneficiary(
      id: id,
      name: name.trim(),
      kind: kind,
      householdSize: householdSize,
      isActive: isActive,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  Map<String, Object> toMap() => {
    'name': name.trim(),
    'kind': kind.value,
    'householdSize': householdSize,
    'isActive': isActive,
  };
}
