import 'package:flutter_test/flutter_test.dart';
import 'package:waqt_al_khayr_mobile/core/location/geo_point.dart';
import 'package:waqt_al_khayr_mobile/features/campaigns/domain/entities/campaign.dart';
import 'package:waqt_al_khayr_mobile/features/campaigns/domain/entities/campaign_category.dart';
import 'package:waqt_al_khayr_mobile/features/campaigns/domain/entities/campaign_overview.dart';
import 'package:waqt_al_khayr_mobile/features/campaigns/domain/services/campaign_lifecycle.dart';
import 'package:waqt_al_khayr_mobile/features/campaigns/domain/services/campaign_query.dart';
import 'package:waqt_al_khayr_mobile/features/campaigns/domain/services/campaign_rules.dart';
import 'package:waqt_al_khayr_mobile/features/campaigns/domain/services/campaign_validator.dart';
import 'package:waqt_al_khayr_mobile/features/campaigns/presentation/campaign_share.dart';
import 'package:waqt_al_khayr_mobile/features/needs/domain/entities/need.dart';

final now = DateTime(2027, 3, 1, 12);

Campaign campaign({
  String id = 'c1',
  String title = 'Un Ramadan pour tous',
  String description = 'Aidons 150 familles avec des paniers.',
  String? categoryId = 'cat-ramadan',
  CampaignStatus status = CampaignStatus.active,
  DateTime? start,
  DateTime? end,
  String? locationName = 'Centre Al Amal',
  double? lat,
  double? lng,
}) =>
    Campaign(
      id: id,
      title: title,
      description: description,
      categoryId: categoryId,
      status: status,
      startDate: start ?? now.subtract(const Duration(days: 5)),
      endDate: end ?? now.add(const Duration(days: 20)),
      locationName: locationName,
      latitude: lat,
      longitude: lng,
      createdAt: now,
      updatedAt: now,
    );

Need need({
  String id = 'n1',
  double target = 50,
  double received = 0,
  bool urgent = false,
  String name = 'Pain',
}) =>
    Need(
      id: id,
      campaignId: 'c1',
      name: name,
      targetQuantity: target,
      unit: 'unités',
      receivedQuantity: received,
      isUrgent: urgent,
      createdAt: now,
      updatedAt: now,
    );

void main() {
  group('CampaignValidator', () {
    test('un brouillon n\'exige qu\'un titre', () {
      final c = campaign(
        description: '',
        categoryId: null,
        locationName: null,
      ).copyWith(startDate: () => null, endDate: () => null);
      expect(
        CampaignValidator.validate(c, const [], PublicationMode.draft, now),
        isEmpty,
      );
    });

    test('un titre trop court est refusé même en brouillon', () {
      final errors = CampaignValidator.validate(
        campaign(title: 'ab'),
        const [],
        PublicationMode.draft,
        now,
      );
      expect(errors.keys, contains(CampaignField.title));
    });

    test('la publication exige tous les champs obligatoires', () {
      final c = campaign(description: '', categoryId: null, locationName: null)
          .copyWith(startDate: () => null, endDate: () => null);
      final errors =
          CampaignValidator.validate(c, const [], PublicationMode.publishNow, now);
      expect(
        errors.keys,
        containsAll([
          CampaignField.description,
          CampaignField.category,
          CampaignField.startDate,
          CampaignField.endDate,
          CampaignField.location,
          CampaignField.needs,
        ]),
      );
    });

    test('une campagne complète est publiable', () {
      expect(
        CampaignValidator.validate(
          campaign(),
          [need()],
          PublicationMode.publishNow,
          now,
        ),
        isEmpty,
      );
    });

    test('la date de fin doit suivre la date de début', () {
      final errors = CampaignValidator.validate(
        campaign(start: now.add(const Duration(days: 3)), end: now.add(const Duration(days: 2))),
        [need()],
        PublicationMode.publishNow,
        now,
      );
      expect(errors.keys, contains(CampaignField.endDate));
    });

    test('programmer exige une date de début future', () {
      final errors = CampaignValidator.validate(
        campaign(),
        [need()],
        PublicationMode.schedule,
        now,
      );
      expect(errors.keys, contains(CampaignField.startDate));
    });

    test('un besoin incomplet bloque l\'enregistrement', () {
      final errors = CampaignValidator.validate(
        campaign(),
        [need(target: 0)],
        PublicationMode.draft,
        now,
      );
      expect(errors.keys, contains(CampaignField.needs));
    });

    test('coordonnées hors limites', () {
      final errors = CampaignValidator.validate(
        campaign(lat: 120, lng: 0),
        [need()],
        PublicationMode.draft,
        now,
      );
      expect(errors.keys, contains(CampaignField.coordinates));
    });
  });

  group('CampaignOverview & règles', () {
    test('progression globale = moyenne des besoins', () {
      final o = CampaignOverview(
        campaign: campaign(),
        needs: [need(received: 35), need(id: 'n2', target: 20, received: 20)],
      );
      expect(o.progress, closeTo((0.7 + 1) / 2, 1e-9));
      expect(o.reachedNeedsCount, 1);
    });

    test('besoin urgent : marqué OU en retard en fin de campagne', () {
      final endingSoon = campaign(end: now.add(const Duration(days: 3)));
      expect(CampaignRules.isEndingSoon(endingSoon, now), isTrue);
      expect(CampaignRules.isNeedUrgent(need(received: 10), endingSoon, now), isTrue);
      expect(CampaignRules.isNeedUrgent(need(received: 40), endingSoon, now), isFalse);
      expect(CampaignRules.isNeedUrgent(need(urgent: true), campaign(), now), isTrue);
      expect(
        CampaignRules.isNeedUrgent(need(urgent: true, received: 50), campaign(), now),
        isFalse,
        reason: 'un besoin atteint n\'est plus urgent',
      );
    });
  });

  group('CampaignLifecycle', () {
    test('transitions autorisées', () {
      expect(
        CampaignLifecycle.canApply(CampaignStatus.active, CampaignAction.suspend),
        isTrue,
      );
      expect(
        CampaignLifecycle.canApply(CampaignStatus.active, CampaignAction.archive),
        isFalse,
        reason: 'il faut clôturer avant d\'archiver',
      );
      expect(
        CampaignLifecycle.canApply(CampaignStatus.completed, CampaignAction.archive),
        isTrue,
      );
    });

    test('statuts automatiques selon les dates', () {
      final scheduled = campaign(
        status: CampaignStatus.scheduled,
        start: now.subtract(const Duration(hours: 1)),
      );
      expect(
        CampaignLifecycle.automaticTransition(scheduled, now),
        CampaignStatus.active,
      );
      final over = campaign(
        start: now.subtract(const Duration(days: 30)),
        end: now.subtract(const Duration(days: 1)),
      );
      expect(
        CampaignLifecycle.automaticTransition(over, now),
        CampaignStatus.completed,
      );
      expect(CampaignLifecycle.automaticTransition(campaign(), now), isNull);
    });
  });

  group('CampaignQuery', () {
    const ramadan = CampaignCategory(id: 'cat-ramadan', name: 'Ramadan');
    const winter = CampaignCategory(id: 'cat-hiver', name: 'Hiver');
    final list = [
      CampaignOverview(
        campaign: campaign(
          id: 'a',
          title: 'Un Aïd solidaire',
          status: CampaignStatus.completed,
          end: now.subtract(const Duration(days: 1)),
          lat: 31.6,
          lng: -7.99,
        ),
        category: ramadan,
        needs: const [],
      ),
      CampaignOverview(
        campaign: campaign(
          id: 'b',
          title: 'Un hiver au chaud',
          categoryId: 'cat-hiver',
          end: now.add(const Duration(days: 4)),
          lat: 34.02,
          lng: -6.84,
        ),
        category: winter,
        needs: [need(name: 'Couvertures')],
      ),
      CampaignOverview(
        campaign: campaign(
          id: 'c',
          title: 'Un Ramadan pour tous',
          end: now.add(const Duration(days: 20)),
          lat: 33.59,
          lng: -7.60,
        ),
        category: ramadan,
        needs: const [],
      ),
    ];

    List<String> ids(CampaignFilter f, {GeoPoint? pos}) => CampaignQuery.apply(
          list,
          f,
          now: now,
          userPosition: pos,
        ).map((o) => o.campaign.id).toList();

    test('recherche insensible aux accents et à la casse', () {
      expect(ids(const CampaignFilter(query: 'aid SOLIDAIRE')), ['a']);
      expect(ids(const CampaignFilter(query: 'COUVERTURES')), ['b']);
    });

    test('filtre par catégorie', () {
      expect(ids(const CampaignFilter(categoryId: 'cat-hiver')), ['b']);
    });

    test('filtres de statut public', () {
      expect(
        ids(const CampaignFilter(publicStatus: PublicStatusFilter.endingSoon)),
        ['b'],
      );
      expect(
        ids(const CampaignFilter(publicStatus: PublicStatusFilter.completed)),
        ['a'],
      );
    });

    test('tri par date de fin : terminées en dernier', () {
      expect(ids(const CampaignFilter()), ['b', 'c', 'a']);
    });

    test('tri par proximité depuis Casablanca', () {
      expect(
        ids(
          const CampaignFilter(sort: CampaignSort.proximity),
          pos: const GeoPoint(33.5731, -7.5898),
        ),
        ['c', 'b', 'a'],
      );
    });
  });

  test('texte de partage', () {
    final text = CampaignShare.buildText(
      CampaignOverview(campaign: campaign(), needs: [need(received: 35)]),
    );
    expect(text, contains('Un Ramadan pour tous'));
    expect(text, contains('Pain : 35/50 unités (il manque 15)'));
    expect(text, contains('Waqt Al Khayr'));
  });

  test('distance haversine Casablanca → Rabat ≈ 87 km', () {
    final d = const GeoPoint(33.5731, -7.5898)
        .distanceKmTo(const GeoPoint(34.0209, -6.8416));
    expect(d, closeTo(87, 3));
  });
}
