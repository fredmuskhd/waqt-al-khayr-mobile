import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Noms des collections Firestore partagés par tous les modules.
/// Chaque module n'écrit que dans les collections de son domaine.
abstract final class FirestoreCollections {
  static const users = 'users';
  static const categories = 'categories';
  static const campaigns = 'campaigns';
  static const needs = 'needs';
  static const needTransactions = 'need_transactions';
  static const needPledgeBalances = 'need_pledge_balances';
  static const commitments = 'commitments';
  static const volunteerSlots = 'volunteer_slots';
  static const waitlist = 'waitlist';
  static const attendance = 'attendance';
  static const locations = 'locations';
  static const campaignLocations = 'campaign_locations';
  static const posts = 'posts';
  static const postMedia = 'post_media';
  static const notifications = 'notifications';
  static const notificationPreferences = 'notification_preferences';
  static const favorites = 'favorites';
  static const badges = 'badges';
  static const userBadges = 'user_badges';
  static const userPreferences = 'user_preferences';
  static const auditLogs = 'audit_logs';
  static const appSettings = 'app_settings';
}

final firestoreProvider = Provider<FirebaseFirestore>(
  (ref) => FirebaseFirestore.instance,
);

final appDatabaseProvider = Provider<AppDatabase>(
  (ref) => AppDatabase(ref.watch(firestoreProvider)),
);

/// Point d'accès central à Cloud Firestore : collections, identifiants UUID,
/// transactions et lots d'écriture.
class AppDatabase {
  AppDatabase(this.firestore);

  final FirebaseFirestore firestore;

  CollectionReference<Map<String, dynamic>> collection(String name) =>
      firestore.collection(name);

  DocumentReference<Map<String, dynamic>> doc(String collection, String id) =>
      firestore.collection(collection).doc(id);

  /// Identifiant UUID v4 (stocké en texte, convention du projet).
  String newId() => generateUuid();

  /// Exécute des lectures/écritures atomiques (quantités, capacités, etc.).
  Future<T> runTransaction<T>(
    Future<T> Function(Transaction transaction) handler,
  ) => firestore.runTransaction(handler);

  WriteBatch batch() => firestore.batch();

  /// Date au format ISO 8601 (convention du projet).
  static String nowIso() => DateTime.now().toUtc().toIso8601String();
}

String generateUuid([Random? random]) {
  final rng = random ?? Random.secure();
  final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}
