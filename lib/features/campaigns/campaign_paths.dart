/// Chemins GoRouter du module Campagnes.
abstract final class CampaignPaths {
  // Espace public
  static const list = '/campaigns';
  static String details(String id) => '/campaigns/$id';

  // Espace administrateur
  static const admin = '/admin/campaigns';
  static const create = '/admin/campaigns/new';
  static const preview = '/admin/campaigns/preview';
  static String edit(String id) => '/admin/campaigns/$id/edit';
  static String collections(String id) => '/admin/campaigns/$id/collections';
  static String history(String id, {String? needId}) =>
      needId == null
          ? '/admin/campaigns/$id/history'
          : '/admin/campaigns/$id/history?need=$needId';
  static String newNeed(String campaignId) =>
      '/admin/campaigns/$campaignId/needs/new';
  static String editNeed(String campaignId, String needId) =>
      '/admin/campaigns/$campaignId/needs/$needId/edit';
}

/// Pages appartenant à d'autres membres de l'équipe, appelées depuis la page
/// de détails. Adaptez ces chemins à ceux de vos coéquipiers.
abstract final class ExternalPaths {
  /// Page 07 — Contribuer à un besoin (module Engagements).
  static String contribute(String campaignId, String needId) =>
      '/campaigns/$campaignId/needs/$needId/contribute';

  /// Page 08 — Engagement bénévole (module Bénévolat).
  static String volunteer(String campaignId) =>
      '/campaigns/$campaignId/volunteer';

  /// Page 10 — Carte des initiatives (module Carte).
  static String map(String campaignId) => '/map?campaign=$campaignId';
}
