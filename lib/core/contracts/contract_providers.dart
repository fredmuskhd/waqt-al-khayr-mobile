import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'commitment_summary_reader.dart';
import 'in_memory_notification_event_bus.dart';
import 'location_lookup.dart';
import 'need_availability_reader.dart';
import 'notification_event_bus.dart';

/// Implémentations temporaires permettant à chaque module de fonctionner
/// avant l'intégration. Le module propriétaire les remplace par
/// `overrideWith` / `overrideWithValue` dans son propre fournisseur.
class FallbackNeedAvailabilityReader implements NeedAvailabilityReader {
  const FallbackNeedAvailabilityReader();

  @override
  Future<double> getAvailableQuantity(String needId) async => 0;
}

class FallbackCommitmentSummaryReader implements CommitmentSummaryReader {
  const FallbackCommitmentSummaryReader();

  @override
  Future<int> getActiveCommitmentsCount() async => 0;

  @override
  Future<int> getCompletedCommitmentsCount(String userId) async => 0;

  @override
  Future<int> getTotalVolunteerHours(String userId) async => 0;
}

class FallbackLocationLookup implements LocationLookup {
  const FallbackLocationLookup();

  @override
  Future<SharedLocation?> getLocation(String locationId) async => null;

  @override
  Stream<List<SharedLocation>> watchLocationsForCampaign(String campaignId) =>
      Stream.value(const <SharedLocation>[]);
}

final needAvailabilityReaderProvider = Provider<NeedAvailabilityReader>(
  (ref) => const FallbackNeedAvailabilityReader(),
);

final commitmentSummaryReaderProvider = Provider<CommitmentSummaryReader>(
  (ref) => const FallbackCommitmentSummaryReader(),
);

final locationLookupProvider = Provider<LocationLookup>(
  (ref) => const FallbackLocationLookup(),
);

final notificationEventBusProvider = Provider<NotificationEventBus>((ref) {
  final bus = InMemoryNotificationEventBus();
  ref.onDispose(bus.dispose);
  return bus;
});
