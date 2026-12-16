import 'package:uuid/uuid.dart';

const _uuid = Uuid();

/// Génère un identifiant UUID v4 (clé primaire TEXT, compatible Firebase).
String newId() => _uuid.v4();
