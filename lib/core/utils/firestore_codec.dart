import 'package:cloud_firestore/cloud_firestore.dart';

/// Petits convertisseurs entre les types Dart et les types Firestore.

Timestamp? toTimestamp(DateTime? value) =>
    value == null ? null : Timestamp.fromDate(value);

DateTime? readDate(Object? value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}

double readDouble(Object? value, [double fallback = 0]) =>
    value is num ? value.toDouble() : fallback;

double? readDoubleOrNull(Object? value) =>
    value is num ? value.toDouble() : null;
