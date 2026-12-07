
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/auth_providers.dart';
import '../domain/favorite.dart';

class FavoriteRepository {
  FavoriteRepository(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _favorites =>
      _firestore.collection('favorites');

  DocumentReference<Map<String, dynamic>> _favorite(
    String userId,
    String campaignId,
  ) => _favorites.doc('${userId}_$campaignId');

  Stream<bool> watchIsFavorite(String userId, String campaignId) {
    return _favorite(userId, campaignId).snapshots().map(
      (snapshot) => snapshot.exists,
    );
  }

  Stream<List<Favorite>> watchFavorites(String userId) {
    return _favorites
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .asyncMap((snapshot) async {
          final favorites = <Favorite>[];
          for (final favorite in snapshot.docs) {
            final campaignId =
                favorite.data()['campaignId'] as String? ?? favorite.id;
            final campaign = await _firestore
                .collection('campaigns')
                .doc(campaignId)
                .get();
            final data = campaign.data();
            if (!campaign.exists || data == null) continue;
            favorites.add(
              Favorite(
                campaignId: campaignId,
                title:
                    data['title'] as String? ??
                    data['name'] as String? ??
                    'Campagne ${campaign.id}',
                description: data['description'] as String? ?? '',
                imageUrl: data['imageUrl'] as String?,
                createdAt: (favorite.data()['createdAt'] as Timestamp?)
                    ?.toDate(),
              ),
            );
          }
          return favorites;
        });
  }

  Future<void> add(String userId, String campaignId) async {
    if (userId.isEmpty || campaignId.isEmpty) {
      throw ArgumentError('Un identifiant de compte et de campagne est requis.');
    }
    await _favorite(userId, campaignId).set({
      'userId': userId,
      'campaignId': campaignId,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> remove(String userId, String campaignId) {
    return _favorite(userId, campaignId).delete();
  }
}

final favoriteRepositoryProvider = Provider<FavoriteRepository>(
  (ref) => FavoriteRepository(ref.watch(firestoreProvider)),
);

final userFavoritesProvider =
    StreamProvider.family<List<Favorite>, String>((ref, userId) {
      return ref.watch(favoriteRepositoryProvider).watchFavorites(userId);
    });

final favoriteCampaignCatalogProvider =
    StreamProvider<List<Map<String, String>>>((ref) {
      return ref.watch(firestoreProvider).collection('campaigns').snapshots().map(
        (snapshot) => snapshot.docs
            .map((document) {
              final data = document.data();
              return {
                'id': document.id,
                'title':
                    data['title'] as String? ??
                    data['name'] as String? ??
                    'Campagne ${document.id}',
                'description': data['description'] as String? ?? '',
                'imageUrl': data['imageUrl'] as String? ?? '',
              };
            })
            .toList(growable: false),
      );
    });

final isCampaignFavoriteProvider =
    StreamProvider.family<bool, ({String userId, String campaignId})>((
      ref,
      params,
    ) {
      return ref
          .watch(favoriteRepositoryProvider)
          .watchIsFavorite(params.userId, params.campaignId);
    });
