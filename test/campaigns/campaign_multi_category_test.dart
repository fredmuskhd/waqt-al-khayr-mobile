import 'package:flutter_test/flutter_test.dart';
import 'package:waqt_al_khayr_mobile/features/campaigns/domain/entities/campaign.dart';
import 'package:waqt_al_khayr_mobile/features/campaigns/domain/entities/campaign_overview.dart';
import 'package:waqt_al_khayr_mobile/features/campaigns/domain/services/campaign_query.dart';

void main() {
  final now = DateTime(2027, 3, 1, 12);

  CampaignOverview overview(
    String id,
    String? categoryId, {
    List<String> extra = const [],
  }) =>
      CampaignOverview(
        campaign: Campaign(
          id: id,
          title: 'Campagne $id',
          status: CampaignStatus.active,
          categoryId: categoryId,
          additionalCategoryIds: extra,
          startDate: now.subtract(const Duration(days: 5)),
          endDate: now.add(const Duration(days: 20)),
          createdAt: now,
          updatedAt: now,
        ),
        needs: const [],
      );

  List<String> ids(List<CampaignOverview> source, String categoryId) =>
      CampaignQuery.apply(
        source,
        CampaignFilter(categoryId: categoryId),
        now: now,
      ).map((o) => o.campaign.id).toList();

  group('Filtre multi-catégories', () {
    final source = [
      overview('a', 'cat-sante'),
      overview('b', 'cat-urgence', extra: ['cat-sante']),
      overview('c', 'cat-hiver'),
    ];

    test('trouve les campagnes dont la catégorie est principale ou supplémentaire', () {
      expect(ids(source, 'cat-sante'), unorderedEquals(['a', 'b']));
    });

    test('ne retourne pas une campagne sans cette catégorie', () {
      expect(ids(source, 'cat-hiver'), ['c']);
    });

    test('une ancienne campagne sans catégories supplémentaires reste filtrable', () {
      expect(ids(source, 'cat-urgence'), ['b']);
    });

    test('allCategoryIds ne contient pas de doublon', () {
      final c = overview('d', 'cat-sante', extra: ['cat-sante', 'cat-hiver'])
          .campaign;
      expect(c.allCategoryIds, ['cat-sante', 'cat-hiver']);
    });
  });
}