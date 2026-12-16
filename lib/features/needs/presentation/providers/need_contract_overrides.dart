import '../../../../core/contracts/contract_providers.dart';
import '../../data/need_availability_reader_impl.dart';
import 'need_providers.dart';

/// Contrats dont le module Besoins est propriétaire.
///
/// À ajouter dans le `ProviderScope` de l'application :
///
/// ```dart
/// ProviderScope(
///   overrides: [
///     ...needsModuleOverrides,
///     // surcharges des autres modules
///   ],
///   child: ...
/// )
/// ```
final needsModuleOverrides = [
  needAvailabilityReaderProvider.overrideWith(
    (ref) => NeedAvailabilityReaderImpl(ref.watch(needRepositoryProvider)),
  ),
];
