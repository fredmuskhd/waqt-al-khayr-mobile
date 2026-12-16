import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/theme/app_theme.dart';
import '../core/widgets/app_card.dart';
import 'routes.dart';

/// Menu secondaire de l'espace administrateur, accessible depuis le tableau
/// de bord : toutes les sections de gestion.
class AdminMenuPage extends StatelessWidget {
  const AdminMenuPage({super.key});

  static const _items = [
    (CupertinoIcons.square_grid_2x2, 'Vue d’ensemble', AppRoutes.admin),
    (CupertinoIcons.folder, 'Campagnes', AppRoutes.adminCampaigns),
    (CupertinoIcons.cube_box, 'Besoins et collectes', AppRoutes.adminNeeds),
    (CupertinoIcons.person_2, 'Engagements', AppRoutes.adminEngagements),
    (
      CupertinoIcons.person_2_fill,
      'Bénéficiaires',
      AppRoutes.adminBeneficiaries,
    ),
    (CupertinoIcons.map, 'Carte et points de collecte', AppRoutes.adminLocations),
    (CupertinoIcons.location, 'Carte interactive', AppRoutes.adminMap),
    (CupertinoIcons.news, 'Actualités', AppRoutes.adminPosts),
    (
      CupertinoIcons.bell,
      'Notifications',
      AppRoutes.adminNotifications,
    ),
    (
      CupertinoIcons.person_crop_circle,
      'Mon profil',
      AppRoutes.adminProfile,
    ),
    (CupertinoIcons.person_crop_circle, 'Gestion des utilisateurs', AppRoutes.adminUsers),
    (CupertinoIcons.chart_bar, 'Rapports', AppRoutes.adminReports),
    (CupertinoIcons.gear, 'Paramètres', AppRoutes.adminSettings),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sections de gestion'),
        backgroundColor: AppColors.ivory,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView.separated(
              padding: const EdgeInsets.all(AppSpacing.md),
              itemCount: _items.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (context, index) {
                final (icon, label, path) = _items[index];
                return AppCard(
                  onTap: () => context.push(path),
                  child: Row(
                    children: [
                      Icon(icon, color: AppColors.forest),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(child: Text(label, style: AppTypography.titleLarge)),
                      const Icon(
                        CupertinoIcons.chevron_right,
                        size: 18,
                        color: AppColors.muted,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
