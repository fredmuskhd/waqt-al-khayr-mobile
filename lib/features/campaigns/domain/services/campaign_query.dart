import '../../../../core/location/geo_point.dart';
import '../entities/campaign.dart';
import '../entities/campaign_overview.dart';
import 'campaign_rules.dart';

/// Filtres de statut de l'espace public (page 05).
enum PublicStatusFilter {
  all('Toutes'),
  ongoing('En cours'),
  endingSoon('Bientôt terminées'),
  upcoming('À venir'),
  completed('Terminées');

  const PublicStatusFilter(this.label);

  final String label;
}

/// Tris disponibles.
enum CampaignSort {
  endDate('Date de fin'),
  newest('Plus récentes'),
  proximity('Proximité');

  const CampaignSort(this.label);

  final String label;
}

/// État complet des filtres d'une liste de campagnes.
class CampaignFilter {
  const CampaignFilter({
    this.query = '',
    this.categoryId,
    this.publicStatus = PublicStatusFilter.all,
    this.adminStatus,
    this.sort = CampaignSort.endDate,
  });

  final String query;
  final String? categoryId;

  /// Utilisé par la liste publique.
  final PublicStatusFilter publicStatus;

  /// Utilisé par la liste administrative (null = tous les statuts).
  final CampaignStatus? adminStatus;
  final CampaignSort sort;

  bool get hasActiveFilters =>
      query.trim().isNotEmpty ||
      categoryId != null ||
      publicStatus != PublicStatusFilter.all ||
      adminStatus != null;

  CampaignFilter copyWith({
    String? query,
    String? Function()? categoryId,
    PublicStatusFilter? publicStatus,
    CampaignStatus? Function()? adminStatus,
    CampaignSort? sort,
  }) =>
      CampaignFilter(
        query: query ?? this.query,
        categoryId: categoryId != null ? categoryId() : this.categoryId,
        publicStatus: publicStatus ?? this.publicStatus,
        adminStatus: adminStatus != null ? adminStatus() : this.adminStatus,
        sort: sort ?? this.sort,
      );
}

/// Applique recherche, filtres et tri. Fonction pure → facilement testable.
abstract final class CampaignQuery {
  static List<CampaignOverview> apply(
    List<CampaignOverview> source,
    CampaignFilter filter, {
    required DateTime now,
    GeoPoint? userPosition,
  }) {
    final terms = normalize(filter.query)
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();

    final result = source.where((o) {
      final c = o.campaign;
      if (filter.categoryId != null &&
          !c.allCategoryIds.contains(filter.categoryId)) {
        return false;
      }
      if (filter.adminStatus != null && c.status != filter.adminStatus) {
        return false;
      }
      if (!_matchesPublicStatus(o, filter.publicStatus, now)) return false;
      if (terms.isNotEmpty) {
        final haystack = normalize([
          c.title,
          c.description,
          c.locationName ?? '',
          c.address ?? '',
          o.category?.name ?? '',
          ...o.needs.map((n) => n.name),
        ].join(' '));
        if (!terms.every(haystack.contains)) return false;
      }
      return true;
    }).toList();

    result.sort((a, b) => _compare(a, b, filter.sort, userPosition));
    return result;
  }

  static bool _matchesPublicStatus(
    CampaignOverview o,
    PublicStatusFilter f,
    DateTime now,
  ) {
    final s = o.campaign.status;
    return switch (f) {
      PublicStatusFilter.all => true,
      PublicStatusFilter.ongoing => s == CampaignStatus.active,
      PublicStatusFilter.endingSoon =>
        CampaignRules.isEndingSoon(o.campaign, now),
      PublicStatusFilter.upcoming => s == CampaignStatus.scheduled,
      PublicStatusFilter.completed => s == CampaignStatus.completed,
    };
  }

  /// Distance entre l'utilisateur et le lieu principal, ou null.
  static double? distanceKm(CampaignOverview o, GeoPoint? userPosition) {
    final c = o.campaign;
    if (userPosition == null || !GeoPoint.isValid(c.latitude, c.longitude)) {
      return null;
    }
    return userPosition.distanceKmTo(GeoPoint(c.latitude!, c.longitude!));
  }

  static int _compare(
    CampaignOverview a,
    CampaignOverview b,
    CampaignSort sort,
    GeoPoint? position,
  ) {
    // Les campagnes terminées / archivées passent toujours après les autres.
    final finished = _bool(a.campaign.status.isFinished)
        .compareTo(_bool(b.campaign.status.isFinished));
    if (finished != 0) return finished;

    switch (sort) {
      case CampaignSort.proximity:
        final byDistance = _compareNullable(
          distanceKm(a, position),
          distanceKm(b, position),
        );
        if (byDistance != 0) return byDistance;
        return _compareNullable(a.campaign.endDate, b.campaign.endDate);
      case CampaignSort.endDate:
        final byEnd = _compareNullable(a.campaign.endDate, b.campaign.endDate);
        if (byEnd != 0) return byEnd;
        return b.campaign.createdAt.compareTo(a.campaign.createdAt);
      case CampaignSort.newest:
        final aDate = a.campaign.startDate ?? a.campaign.createdAt;
        final bDate = b.campaign.startDate ?? b.campaign.createdAt;
        return bDate.compareTo(aDate);
    }
  }

  static int _bool(bool v) => v ? 1 : 0;

  /// Tri croissant, valeurs nulles en dernier.
  static int _compareNullable<T extends Comparable<dynamic>>(T? a, T? b) {
    if (a == null && b == null) return 0;
    if (a == null) return 1;
    if (b == null) return -1;
    return a.compareTo(b);
  }

  /// Minuscules sans accents : « Aïd » et « aid » doivent correspondre.
  static String normalize(String input) {
    const from = 'àâäáãåçéèêëíìîïñóòôöõúùûüýÿœæ';
    const to = 'aaaaaaceeeeiiiinooooouuuuyyoa';
    final lower = input.toLowerCase();
    final buffer = StringBuffer();
    for (final rune in lower.runes) {
      final char = String.fromCharCode(rune);
      final index = from.indexOf(char);
      buffer.write(index >= 0 ? to[index] : char);
    }
    return buffer.toString();
  }
}
