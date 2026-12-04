import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../domain/entities/need.dart';
import '../domain/entities/need_transaction.dart';

extension NeedRowMapper on NeedRow {
  Need toEntity() => Need(
        id: id,
        campaignId: campaignId,
        name: name,
        description: description,
        targetQuantity: targetQuantity,
        unit: unit,
        receivedQuantity: receivedQuantity,
        distributedQuantity: distributedQuantity,
        isUrgent: isUrgent,
        isActive: isActive,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );
}

extension NeedEntityMapper on Need {
  /// Companion d'insertion (quantités initiales comprises).
  NeedsCompanion toInsertCompanion() => NeedsCompanion.insert(
        id: id,
        campaignId: campaignId,
        name: name.trim(),
        description: Value(_nullIfBlank(description)),
        targetQuantity: targetQuantity,
        unit: unit.trim(),
        receivedQuantity: Value(receivedQuantity),
        distributedQuantity: Value(distributedQuantity),
        isUrgent: Value(isUrgent),
        isActive: Value(isActive),
        createdAt: createdAt,
        updatedAt: updatedAt,
      );

  /// Companion de modification : uniquement les champs éditables.
  /// Les quantités reçues/distribuées ne passent QUE par les mouvements.
  NeedsCompanion toEditableFieldsCompanion(DateTime now) => NeedsCompanion(
        name: Value(name.trim()),
        description: Value(_nullIfBlank(description)),
        targetQuantity: Value(targetQuantity),
        unit: Value(unit.trim()),
        isUrgent: Value(isUrgent),
        isActive: Value(isActive),
        updatedAt: Value(now),
      );
}

extension NeedTransactionRowMapper on NeedTransactionRow {
  NeedTransaction toEntity({String? needName, String? unit, String? userName}) =>
      NeedTransaction(
        id: id,
        needId: needId,
        userId: userId,
        type: TransactionType.fromDb(transactionType),
        quantity: quantity,
        note: note,
        receivedAfter: receivedAfter,
        distributedAfter: distributedAfter,
        createdAt: createdAt,
        needName: needName,
        unit: unit,
        userName: userName,
      );
}

String? _nullIfBlank(String? v) =>
    (v == null || v.trim().isEmpty) ? null : v.trim();
