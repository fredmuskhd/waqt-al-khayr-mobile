import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/theme/app_theme.dart';

class AppNavigationShell extends StatelessWidget {
  const AppNavigationShell({
    required this.child,
    required this.isAdmin,
    required this.location,
    this.homePath = '/donor',
    super.key,
  });

  static const actionGap = 12.0;

  final Widget child;
  final bool isAdmin;
  final String location;
  final String homePath;

  static const _publicDestinations = [
    _Destination(
      label: 'Accueil',
      path: '/donor',
      icon: CupertinoIcons.house,
      selectedIcon: CupertinoIcons.house_fill,
    ),
    _Destination(
      label: 'Campagnes',
      path: '/campaigns',
      icon: CupertinoIcons.heart,
      selectedIcon: CupertinoIcons.heart_fill,
    ),
    _Destination(
      label: 'Carte',
      path: '/map',
      icon: CupertinoIcons.map,
      selectedIcon: CupertinoIcons.map_fill,
    ),
    _Destination(
      label: 'Mes actions',
      path: '/actions',
      icon: CupertinoIcons.checkmark_circle,
      selectedIcon: CupertinoIcons.checkmark_circle_fill,
    ),
    _Destination(
      label: 'Profil',
      path: '/profile',
      icon: CupertinoIcons.person,
      selectedIcon: CupertinoIcons.person_fill,
    ),
  ];

  static const _adminDestinations = [
    _Destination(
      label: 'Tableau',
      path: '/admin',
      icon: CupertinoIcons.square_grid_2x2,
      selectedIcon: CupertinoIcons.square_grid_2x2_fill,
    ),
    _Destination(
      label: 'Campagnes',
      path: '/admin/campaigns',
      icon: CupertinoIcons.folder,
      selectedIcon: CupertinoIcons.folder_fill,
    ),
    _Destination(
      label: 'Engagements',
      path: '/admin/engagements',
      icon: CupertinoIcons.person_2,
      selectedIcon: CupertinoIcons.person_2_fill,
    ),
    _Destination(
      label: 'Utilisateurs',
      path: '/admin/users',
      icon: CupertinoIcons.person_crop_circle,
      selectedIcon: CupertinoIcons.person_crop_circle_fill,
    ),
    _Destination(
      label: 'Paramètres',
      path: '/admin/settings',
      icon: CupertinoIcons.gear,
      selectedIcon: CupertinoIcons.gear_solid,
    ),
  ];

  String _targetPath(_Destination destination, int index) =>
      !isAdmin && index == 0 ? homePath : destination.path;

  int _currentIndex(List<_Destination> destinations) {
    var best = -1;
    var bestLength = -1;
    for (var i = 0; i < destinations.length; i++) {
      final path = _targetPath(destinations[i], i);
      final matches = location == path || location.startsWith('$path/');
      if (matches && path.length > bestLength) {
        best = i;
        bestLength = path.length;
      }
    }
    if (!isAdmin && best < 0 && location == '/volunteer') return 0;
    return best < 0 ? 0 : best;
  }

  @override
  Widget build(BuildContext context) {
    final destinations = isAdmin ? _adminDestinations : _publicDestinations;
    final currentIndex = _currentIndex(destinations);

    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: currentIndex,
        onDestinationSelected: (index) {
          final path = _targetPath(destinations[index], index);
          if (path != location) context.go(path);
        },
        destinations: [
          for (final destination in destinations)
            NavigationDestination(
              icon: Icon(destination.icon),
              selectedIcon: Icon(destination.selectedIcon),
              label: destination.label,
            ),
        ],
      ),
    );
  }
}

class AppFeaturePage extends StatelessWidget {
  const AppFeaturePage({
    required this.title,
    required this.message,
    required this.icon,
    this.action,
    super.key,
  });

  final String title;
  final String message;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Waqt Al Khayr'),
        backgroundColor: AppColors.ivory,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 32, color: AppColors.forest),
                  const SizedBox(height: AppSpacing.md),
                  Text(title, style: AppTypography.headlineMedium),
                  const SizedBox(height: AppSpacing.sm),
                  Text(message, textAlign: TextAlign.center),
                  if (action != null) ...[
                    const SizedBox(height: AppSpacing.lg),
                    action!,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Destination {
  const _Destination({
    required this.label,
    required this.path,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final String path;
  final IconData icon;
  final IconData selectedIcon;
}
