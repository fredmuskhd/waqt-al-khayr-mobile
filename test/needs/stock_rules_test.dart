import 'package:flutter_test/flutter_test.dart';
import 'package:waqt_al_khayr_mobile/features/needs/domain/entities/need.dart';
import 'package:waqt_al_khayr_mobile/features/needs/domain/entities/need_transaction.dart';
import 'package:waqt_al_khayr_mobile/features/needs/domain/services/stock_rules.dart';

void main() {
  const s = StockState(received: 35, distributed: 20); // exemple du document

  group('StockRules.apply', () {
    test('une réception augmente la quantité reçue', () {
      expect(
        StockRules.apply(s, TransactionType.received, 10),
        const StockState(received: 45, distributed: 20),
      );
    });

    test('une distribution est limitée au stock disponible', () {
      expect(
        StockRules.apply(s, TransactionType.distributed, 15),
        const StockState(received: 35, distributed: 35),
      );
      expect(
        () => StockRules.apply(s, TransactionType.distributed, 16),
        throwsA(isA<StockRuleException>()),
      );
    });

    test('une correction négative ne descend pas sous le distribué', () {
      expect(
        StockRules.apply(s, TransactionType.adjustmentOut, 15),
        const StockState(received: 20, distributed: 20),
      );
      expect(
        () => StockRules.apply(s, TransactionType.adjustmentOut, 15.5),
        throwsA(isA<StockRuleException>()),
      );
    });

    test('les quantités nulles, négatives ou invalides sont refusées', () {
      for (final q in [0.0, -1.0, double.nan, double.infinity]) {
        expect(
          () => StockRules.apply(s, TransactionType.received, q),
          throwsA(isA<StockRuleException>()),
          reason: 'quantité $q',
        );
      }
    });

    test('maxQuantity', () {
      expect(StockRules.maxQuantity(s, TransactionType.distributed), 15);
      expect(StockRules.maxQuantity(s, TransactionType.received), isNull);
    });
  });

  group('Need', () {
    final now = DateTime(2027);
    Need need({double target = 50, double received = 35, double distributed = 20}) =>
        Need(
          id: 'n',
          campaignId: 'c',
          name: 'Pain',
          targetQuantity: target,
          unit: 'unités',
          receivedQuantity: received,
          distributedQuantity: distributed,
          createdAt: now,
          updatedAt: now,
        );

    test('progression = reçus / objectif (70 %, pas 84 %)', () {
      expect(need().progress, closeTo(0.70, 1e-9));
    });

    test('quantité restante et stock', () {
      expect(need().remainingQuantity, 15);
      expect(need().availableStock, 15);
    });

    test('progression bornée à 100 % et restant jamais négatif', () {
      final n = need(received: 60);
      expect(n.progress, 1);
      expect(n.remainingQuantity, 0);
      expect(n.isReached, isTrue);
    });
  });
}
