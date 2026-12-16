import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../admin/campaigns/presentation/pages/admin_campaigns_page.dart';
import '../admin/campaigns/presentation/pages/campaign_form_page.dart';
import '../admin/campaigns/presentation/pages/campaign_preview_page.dart';
import '../admin/needs/presentation/pages/collection_tracking_page.dart';
import '../admin/needs/presentation/pages/movements_history_page.dart';
import '../admin/needs/presentation/pages/need_form_page.dart';
import 'campaign_paths.dart';
import 'domain/entities/campaign_overview.dart';
import '../donors/presentation/contribute_need_page.dart';
import 'presentation/pages/campaign_details_page.dart';
import 'presentation/pages/campaigns_page.dart';
import '../volunteers/presentation/volunteers_page.dart';

export 'campaign_paths.dart';

/// Routes du module Campagnes, à ajouter au GoRouter de l'application :
///
/// ```dart
/// GoRouter(routes: [
///   ...campaignPublicRoutes,
///   ...campaignAdminRoutes,
///   // autres modules
/// ]);
/// ```
///
/// Si l'application utilise un `ShellRoute` / `StatefulShellRoute` pour la
/// barre de navigation, placez `campaignPublicRoutes` dans la branche
/// « Campagnes » et `campaignAdminRoutes` dans l'espace administrateur.
final List<RouteBase> campaignPublicRoutes = [
  GoRoute(
    path: CampaignPaths.list,
    builder: (context, state) => const CampaignsPage(),
    routes: [
      GoRoute(
        path: ':id',
        builder: (context, state) =>
            CampaignDetailsPage(campaignId: state.pathParameters['id']!),
        routes: [
          GoRoute(
            path: 'needs/:needId/contribute',
            builder: (context, state) => ContributeNeedPage(
              campaignId: state.pathParameters['id']!,
              needId: state.pathParameters['needId']!,
            ),
          ),
          GoRoute(
            path: 'volunteer',
            builder: (context, state) =>
                VolunteersPage(campaignId: state.pathParameters['id']!),
          ),
        ],
      ),
    ],
  ),
];

final List<RouteBase> campaignAdminRoutes = [
  // Entree Besoins et collectes du menu admin : on choisit d'abord une campagne.
  GoRoute(
    path: AppRoutes.adminNeeds,
    redirect: (context, state) => CampaignPaths.admin,
  ),
  GoRoute(
    path: CampaignPaths.admin,
    builder: (context, state) => const AdminCampaignsPage(),
    routes: [
      GoRoute(
        path: 'new',
        builder: (context, state) => const CampaignFormPage(),
      ),
      GoRoute(
        path: 'preview',
        builder: (context, state) => CampaignPreviewPage(
          overview: state.extra is CampaignOverview
              ? state.extra! as CampaignOverview
              : null,
        ),
      ),
      GoRoute(
        path: ':id/edit',
        builder: (context, state) =>
            CampaignFormPage(campaignId: state.pathParameters['id']),
      ),
      GoRoute(
        path: ':id/collections',
        builder: (context, state) =>
            CollectionTrackingPage(campaignId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: ':id/history',
        builder: (context, state) => MovementsHistoryPage(
          campaignId: state.pathParameters['id']!,
          needId: state.uri.queryParameters['need'],
        ),
      ),
      GoRoute(
        path: ':id/needs/new',
        builder: (context, state) =>
            NeedFormPage(campaignId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: ':id/needs/:needId/edit',
        builder: (context, state) => NeedFormPage(
          campaignId: state.pathParameters['id']!,
          needId: state.pathParameters['needId'],
        ),
      ),
    ],
  ),
];
