import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/contracts/location_lookup.dart';
import '../../auth/data/auth_providers.dart';
import '../domain/location.dart';

class LocationRepository implements LocationLookup {
  LocationRepository(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _locations =>
      _firestore.collection('locations');
  CollectionReference<Map<String, dynamic>> get _campaignLocations =>
      _firestore.collection('campaign_locations');

  Stream<List<Location>> watchLocations({
    bool activeOnly = true,
    String? campaignId,
  }) {
    final source = campaignId == null
        ? _locations.snapshots().map(
            (snapshot) => snapshot.docs
                .map(
                  (document) =>
                      Location.fromMap(document.id, document.data()),
                )
                .toList(growable: false),
          )
        : _campaignLocations
              .where('campaignId', isEqualTo: campaignId)
              .snapshots()
              .asyncMap((snapshot) async {
                final locationIds = snapshot.docs
                    .map((document) => document.data()['locationId'])
                    .whereType<String>()
                    .toSet();
                final documents = await Future.wait(
                  locationIds.map((id) => _locations.doc(id).get()),
                );
                return documents
                    .where((document) => document.exists)
                    .map(
                      (document) => Location.fromMap(
                        document.id,
                        document.data()!,
                      ),
                    )
                    .toList(growable: false);
              });

    return source.map((items) {
      final locations = items
          .where((location) => !activeOnly || location.isActive)
          .toList();
      locations.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
      return locations;
    });
  }

  @override
  Future<SharedLocation?> getLocation(String locationId) async {
    final snapshot = await _locations.doc(locationId).get();
    final data = snapshot.data();
    if (!snapshot.exists || data == null) return null;
    return _toSharedLocation(Location.fromMap(snapshot.id, data));
  }

  @override
  Stream<List<SharedLocation>> watchLocationsForCampaign(String campaignId) {
    return _campaignLocations
        .where('campaignId', isEqualTo: campaignId)
        .snapshots()
        .asyncMap((snapshot) async {
          final ids = snapshot.docs
              .map((document) => document.data()['locationId'])
              .whereType<String>()
              .toSet();
          final locations = await Future.wait(
            ids.map((id) => _locations.doc(id).get()),
          );
          return locations
              .where((document) => document.exists)
              .map(
                (document) => Location.fromMap(
                  document.id,
                  document.data()!,
                ),
              )
              .where((location) => location.isActive)
              .map(_toSharedLocation)
              .toList(growable: false);
        });
  }

  Future<void> save(Location location) async {
    final ref = location.id.isEmpty
        ? _locations.doc()
        : _locations.doc(location.id);
    final data = location.toMap();
    final previousRelations = await _campaignLocations
        .where('locationId', isEqualTo: ref.id)
        .get();
    final previousCampaignIds = previousRelations.docs
        .map((document) => document.data()['campaignId'])
        .whereType<String>()
        .toSet();
    final campaignIds = location.campaignIds.toSet();
    final batch = _firestore.batch();
    if (location.id.isEmpty) {
      batch.set(ref, {
        ...data,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } else {
      batch.set(ref, {
        ...data,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }
    for (final relation in previousRelations.docs) {
      if (!campaignIds.contains(relation.data()['campaignId'])) {
        batch.delete(relation.reference);
      }
    }
    for (final campaignId in campaignIds.difference(previousCampaignIds)) {
      batch.set(_campaignLocations.doc(), {
        'campaignId': campaignId,
        'locationId': ref.id,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }

  Future<void> delete(String locationId) async {
    final relations = await _campaignLocations
        .where('locationId', isEqualTo: locationId)
        .get();
    final batch = _firestore.batch();
    batch.delete(_locations.doc(locationId));
    for (final relation in relations.docs) {
      batch.delete(relation.reference);
    }
    await batch.commit();
  }

  SharedLocation _toSharedLocation(Location location) => SharedLocation(
    id: location.id,
    name: location.name,
    address: location.address,
    latitude: location.latitude,
    longitude: location.longitude,
  );
}

final locationRepositoryProvider = Provider<LocationRepository>((ref) {
  return LocationRepository(ref.watch(firestoreProvider));
});

final locationLookupProvider = Provider<LocationLookup>((ref) {
  return ref.watch(locationRepositoryProvider);
});

final locationsProvider = StreamProvider<List<Location>>((ref) {
  return ref.watch(locationRepositoryProvider).watchLocations();
});

final managedLocationsProvider = StreamProvider<List<Location>>((ref) {
  return ref
      .watch(locationRepositoryProvider)
      .watchLocations(activeOnly: false);
});
