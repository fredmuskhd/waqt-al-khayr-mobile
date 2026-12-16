import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_database.dart';

final backupServiceProvider = Provider<BackupService>(
  (ref) => BackupService(ref.watch(appDatabaseProvider)),
);

/// Sauvegarde / restauration JSON des collections (réservé à l'administrateur,
/// appliqué par les règles Firestore des collections concernées).
class BackupService {
  BackupService(this._db);

  final AppDatabase _db;

  static const _format = 'waqt-al-khayr-backup';
  static const _version = 1;
  static const _batchLimit = 400;

  Future<String> exportJson(List<String> collections) async {
    final data = <String, Object?>{};
    for (final name in collections) {
      final snapshot = await _db.collection(name).get();
      data[name] = {
        for (final doc in snapshot.docs) doc.id: encodeValue(doc.data()),
      };
    }
    return const JsonEncoder.withIndent('  ').convert({
      'format': _format,
      'version': _version,
      'createdAt': AppDatabase.nowIso(),
      'collections': data,
    });
  }

  /// Restaure les documents d'une sauvegarde. Retourne le nombre de documents
  /// écrits. Lève [FormatException] si le fichier n'est pas valide.
  Future<int> restoreJson(String json) async {
    final Object? decoded;
    try {
      decoded = jsonDecode(json);
    } on FormatException {
      throw const FormatException('Le fichier de sauvegarde est illisible.');
    }
    if (decoded is! Map ||
        decoded['format'] != _format ||
        decoded['collections'] is! Map) {
      throw const FormatException('Ce fichier n’est pas une sauvegarde valide.');
    }

    var written = 0;
    var batch = _db.batch();
    var pending = 0;
    final collections = decoded['collections'] as Map;
    for (final entry in collections.entries) {
      final docs = entry.value;
      if (docs is! Map) {
        throw const FormatException('Structure de sauvegarde invalide.');
      }
      for (final docEntry in docs.entries) {
        final value = decodeValue(docEntry.value);
        if (value is! Map<String, dynamic>) {
          throw const FormatException('Document de sauvegarde invalide.');
        }
        batch.set(
          _db.doc(entry.key as String, docEntry.key as String),
          value,
        );
        pending++;
        written++;
        if (pending == _batchLimit) {
          await batch.commit();
          batch = _db.batch();
          pending = 0;
        }
      }
    }
    if (pending > 0) await batch.commit();
    return written;
  }

  static Object? encodeValue(Object? value) {
    if (value is Timestamp) return {'__timestamp': value.toDate().toUtc().toIso8601String()};
    if (value is GeoPoint) {
      return {'__geo': [value.latitude, value.longitude]};
    }
    if (value is Map) {
      return {for (final e in value.entries) e.key.toString(): encodeValue(e.value)};
    }
    if (value is List) return value.map(encodeValue).toList();
    return value;
  }

  static Object? decodeValue(Object? value) {
    if (value is Map) {
      if (value.length == 1 && value['__timestamp'] is String) {
        return Timestamp.fromDate(DateTime.parse(value['__timestamp'] as String));
      }
      if (value.length == 1 && value['__geo'] is List) {
        final geo = value['__geo'] as List;
        return GeoPoint((geo[0] as num).toDouble(), (geo[1] as num).toDouble());
      }
      return <String, dynamic>{
        for (final e in value.entries) e.key.toString(): decodeValue(e.value),
      };
    }
    if (value is List) return value.map(decodeValue).toList();
    return value;
  }
}
