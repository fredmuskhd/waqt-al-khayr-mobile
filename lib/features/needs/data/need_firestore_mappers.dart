import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/utils/firestore_codec.dart';
import '../domain/entities/need.dart';
import '../domain/entities/need_transaction.dart';

/// Document Firestore -> entité [Need].
Need needFromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
  final d = doc.data() ?? const <String, dynamic>{};
  final epoch = DateTime.fromMillisecondsSinceEpoch(0);
  return Need(
    id: doc.id,
    campaignId: d['campaignId'] as String? ?? '',
    name: d['name'] as String? ?? '',
    description: d['description'] as String?,
    targetQuantity: readDouble(d['targetQuantity']),
    unit: d['unit'] as String? ?? '',
    receivedQuantity: readDouble(d['receivedQuantity']),
    distributedQuantity: readDouble(d['distributedQuantity']),
    isUrgent: d['isUrgent'] as bool? ?? false,
    isActive: d['isActive'] as bool? ?? true,
    createdAt: readDate(d['createdAt']) ?? epoch,
    updatedAt: readDate(d['updatedAt']) ?? epoch,
  );
}

/// Tous les champs (création d'un besoin).
Map<String, dynamic> needToMap(Need n) => {
      'campaignId': n.campaignId,
      'name': n.name,
      'description': n.description,
      'targetQuantity': n.targetQuantity,
      'unit': n.unit,
      'receivedQuantity': n.receivedQuantity,
      'distributedQuantity': n.distributedQuantity,
      'isUrgent': n.isUrgent,
      'isActive': n.isActive,
      'createdAt': Timestamp.fromDate(n.createdAt),
      'updatedAt': Timestamp.fromDate(n.updatedAt),
    };

/// Champs modifiables seulement : les quantités reçues / distribuées ne sont
/// jamais touchées ici (elles ne changent que par les mouvements de stock).
Map<String, dynamic> needEditableFields(Need n, DateTime now) => {
      'name': n.name,
      'description': n.description,
      'targetQuantity': n.targetQuantity,
      'unit': n.unit,
      'isUrgent': n.isUrgent,
      'updatedAt': Timestamp.fromDate(now),
    };

/// Document Firestore -> [NeedTransaction].
NeedTransaction needTransactionFromDoc(
  DocumentSnapshot<Map<String, dynamic>> doc,
) {
  final d = doc.data() ?? const <String, dynamic>{};
  final typeValue = d['transactionType'] as String?;
  return NeedTransaction(
    id: doc.id,
    needId: d['needId'] as String? ?? '',
    userId: d['userId'] as String? ?? '',
    type: TransactionType.values.firstWhere((t) => t.dbValue == typeValue),
    quantity: readDouble(d['quantity']),
    note: d['note'] as String?,
    receivedAfter: readDouble(d['receivedAfter']),
    distributedAfter: readDouble(d['distributedAfter']),
    createdAt:
        readDate(d['createdAt']) ?? DateTime.fromMillisecondsSinceEpoch(0),
    needName: d['needName'] as String?,
    unit: d['unit'] as String?,
    userName: d['userName'] as String?,
    beneficiaryId: d['beneficiaryId'] as String?,
    beneficiaryName: d['beneficiaryName'] as String?,
  );
}

/// [NeedTransaction] -> champs du document.
///
/// `campaignId`, `needName`, `unit` et `userName` sont dupliqués dans le
/// mouvement (dénormalisation) : Firestore n'a pas de jointure, et cela permet
/// d'afficher l'historique d'une campagne avec une seule requête.
Map<String, dynamic> needTransactionToMap(
  NeedTransaction t, {
  required String campaignId,
  String? userName,
}) =>
    {
      'needId': t.needId,
      'campaignId': campaignId,
      'userId': t.userId,
      'userName': userName,
      'needName': t.needName,
      'unit': t.unit,
      'transactionType': t.type.dbValue,
      'quantity': t.quantity,
      'note': t.note,
      'receivedAfter': t.receivedAfter,
      'distributedAfter': t.distributedAfter,
      if (t.beneficiaryId != null) 'beneficiaryId': t.beneficiaryId,
      if (t.beneficiaryName != null) 'beneficiaryName': t.beneficiaryName,
      'createdAt': Timestamp.fromDate(t.createdAt),
    };
