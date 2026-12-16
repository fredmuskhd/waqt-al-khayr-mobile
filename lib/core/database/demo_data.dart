import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_database.dart';

/// Chaque module fournit son propre jeu de données de démonstration en
/// implémentant ce contrat, puis l'ajoute via [demoDataContributorsProvider].
abstract interface class DemoDataContributor {
  String get name;

  Future<void> seed(AppDatabase database);
}

final demoDataContributorsProvider = Provider<List<DemoDataContributor>>(
  (ref) => const [],
);

final demoDataSeederProvider = Provider<DemoDataSeeder>(
  (ref) => DemoDataSeeder(
    ref.watch(appDatabaseProvider),
    ref.watch(demoDataContributorsProvider),
  ),
);

/// Initialise les données de démonstration une seule fois par projet
/// (marqueur `app_settings/demo_seed`, administrateur uniquement).
class DemoDataSeeder {
  DemoDataSeeder(this._db, this._contributors);

  final AppDatabase _db;
  final List<DemoDataContributor> _contributors;

  Future<bool> isSeeded() async {
    final marker = await _db.doc(FirestoreCollections.appSettings, 'demo_seed').get();
    return marker.exists;
  }

  /// Retourne `false` si les données existent déjà, sinon les crée.
  Future<bool> seedIfNeeded() async {
    if (await isSeeded()) return false;
    for (final contributor in _contributors) {
      await contributor.seed(_db);
    }
    await _db.doc(FirestoreCollections.appSettings, 'demo_seed').set({
      'seededAt': AppDatabase.nowIso(),
      'modules': _contributors.map((c) => c.name).toList(),
    });
    return true;
  }
}
