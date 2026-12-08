import 'package:cross_file/cross_file.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/auth_providers.dart';
import '../domain/post.dart';
import '../domain/post_media.dart';

class PostRepository {
  PostRepository(this._firestore, this._storage);

  final FirebaseFirestore _firestore;
  final FirebaseStorage _storage;

  CollectionReference<Map<String, dynamic>> get _posts =>
      _firestore.collection('posts');
  CollectionReference<Map<String, dynamic>> get _media =>
      _firestore.collection('post_media');

  Stream<List<Post>> watchPosts({
    required bool includeUnpublished,
    String? campaignId,
  }) {
    return (includeUnpublished
            ? _posts.orderBy('createdAt', descending: true)
            : _posts
                  .where('isPublished', isEqualTo: true)
                  .orderBy('createdAt', descending: true))
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((document) => Post.fromMap(document.id, document.data()))
              .where(
                (post) =>
                    (includeUnpublished || post.isPublished) &&
                    post.matchesCampaign(campaignId),
              )
              .toList(growable: false),
        );
  }

  Stream<List<PostMedia>> watchMedia(String postId) {
    return _media
        .where('postId', isEqualTo: postId)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map(
                (document) => PostMedia.fromMap(document.id, document.data()),
              )
              .toList(growable: false),
        );
  }

  Stream<List<Map<String, String>>> watchCampaigns({
    required bool includeDrafts,
  }) {
    Query<Map<String, dynamic>> query = _firestore.collection('campaigns');
    if (!includeDrafts) {
      query = query.where(
        'status',
        whereIn: const ['scheduled', 'active', 'completed'],
      );
    }
    return query
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((document) {
                final data = document.data();
                return {
                  'id': document.id,
                  'title':
                      data['title'] as String? ??
                      data['name'] as String? ??
                      'Campagne ${document.id}',
                };
              })
              .toList(growable: false),
        );
  }

  Future<void> create({
    required String title,
    required String body,
    required String category,
    required bool isPublished,
    String? imageUrl,
    String? campaignId,
    required String authorId,
    List<XFile> images = const [],
  }) async {
    final post = _posts.doc();
    final media = await _uploadMedia(post.id, images);
    final batch = _firestore.batch();
    batch.set(post, {
      'title': title.trim(),
      'body': body.trim(),
      'category': category.trim(),
      'isPublished': isPublished,
      'imageUrl': media.firstOrNull?.url ?? _nullableTrimmed(imageUrl),
      'campaignId': _nullableTrimmed(campaignId),
      'authorId': authorId,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    for (final item in media) {
      batch.set(_media.doc(item.id), {
        'postId': post.id,
        'url': item.url,
        'caption': item.caption,
        'storagePath': 'posts/${post.id}/${item.id}',
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }

  Future<void> update({
    required String postId,
    required String title,
    required String body,
    required String category,
    required bool isPublished,
    String? imageUrl,
    String? campaignId,
    List<XFile> images = const [],
  }) async {
    final media = await _uploadMedia(postId, images);
    final batch = _firestore.batch();
    batch.update(_posts.doc(postId), {
      'title': title.trim(),
      'body': body.trim(),
      'category': category.trim(),
      'isPublished': isPublished,
      'imageUrl': media.firstOrNull?.url ?? _nullableTrimmed(imageUrl),
      'campaignId': _nullableTrimmed(campaignId),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    for (final item in media) {
      batch.set(_media.doc(item.id), {
        'postId': postId,
        'url': item.url,
        'caption': item.caption,
        'storagePath': 'posts/$postId/${item.id}',
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }

  Future<void> delete(String postId) async {
    final media = await _media.where('postId', isEqualTo: postId).get();
    final batch = _firestore.batch();
    batch.delete(_posts.doc(postId));
    for (final item in media.docs) {
      batch.delete(item.reference);
    }
    await batch.commit();
    for (final item in media.docs) {
      final path = item.data()['storagePath'];
      if (path is String && path.isNotEmpty) {
        await _storage.ref(path).delete();
      }
    }
  }

  Future<List<PostMedia>> _uploadMedia(
    String postId,
    List<XFile> images,
  ) async {
    final result = <PostMedia>[];
    for (final image in images) {
      final mediaRef = _media.doc();
      final storagePath = 'posts/$postId/${mediaRef.id}';
      final extension = image.name.split('.').last.toLowerCase();
      final contentType = switch (extension) {
        'png' => 'image/png',
        'webp' => 'image/webp',
        'heic' || 'heif' => 'image/heic',
        _ => 'image/jpeg',
      };
      final upload = await _storage
          .ref(storagePath)
          .putData(
            await image.readAsBytes(),
            SettableMetadata(contentType: contentType),
          );
      result.add(
        PostMedia(
          id: mediaRef.id,
          postId: postId,
          url: await upload.ref.getDownloadURL(),
        ),
      );
    }
    return result;
  }

  String? _nullableTrimmed(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }
}

final postRepositoryProvider = Provider<PostRepository>((ref) {
  return PostRepository(
    ref.watch(firestoreProvider),
    ref.watch(firebaseStorageProvider),
  );
});

final publishedPostsProvider = StreamProvider<List<Post>>((ref) {
  return ref
      .watch(postRepositoryProvider)
      .watchPosts(includeUnpublished: false);
});

final postFeedProvider =
    StreamProvider.family<List<Post>, ({bool manage, String? campaignId})>((
      ref,
      filter,
    ) {
      return ref
          .watch(postRepositoryProvider)
          .watchPosts(
            includeUnpublished: filter.manage,
            campaignId: filter.campaignId,
          );
    });

final managedPostsProvider = StreamProvider<List<Post>>((ref) {
  return ref.watch(postRepositoryProvider).watchPosts(includeUnpublished: true);
});

final postMediaProvider = StreamProvider.family<List<PostMedia>, String>((
  ref,
  postId,
) {
  return ref.watch(postRepositoryProvider).watchMedia(postId);
});

final postCampaignsProvider =
    StreamProvider.family<List<Map<String, String>>, bool>((ref, manage) {
      return ref
          .watch(postRepositoryProvider)
          .watchCampaigns(includeDrafts: manage);
    });
