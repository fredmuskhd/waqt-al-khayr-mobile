import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/config/firebase_bootstrap.dart';
import '../features/auth/data/auth_providers.dart';
import '../features/auth/domain/user_profile.dart';
import '../features/auth/presentation/pages/auth_pages.dart';
import '../features/auth/presentation/pages/system_pages.dart';
import '../features/auth/presentation/sign_out_button.dart';
import '../features/home/presentation/home_page.dart';
import '../features/onboarding/data/onboarding_store.dart';
import '../features/onboarding/presentation/onboarding_page.dart';
import '../features/splash/presentation/splash_page.dart';
import 'admin_menu_page.dart';
import 'navigation_shell.dart';
import 'page_transitions.dart';
import 'route_access.dart';
import 'routes.dart';

/// Routes supplémentaires fournies par les modules (ex. `/campaigns/:id`).
/// Elles sont placées AVANT les écrans provisoires : une route fournie ici
/// avec le même chemin remplace l'écran provisoire correspondant.
final extraPublicRoutesProvider = Provider<List<RouteBase>>((ref) => const []);
final extraAdminRoutesProvider = Provider<List<RouteBase>>((ref) => const []);

final appRouterProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefreshNotifier();
  final onboardingStore = ref.read(onboardingStoreProvider);
  final bootstrap = ref.read(firebaseBootstrapProvider);
  refresh.listenTo(onboardingStore);
  if (bootstrap.isReady) {
    ref.listen(authSessionProvider, (_, next) {
      if (next.isLoading || next.hasError || next.asData != null) {
        refresh.refreshRoutes();
      }
    });
  }

  GoRoute simple(String path, Widget Function() builder) => GoRoute(
    path: path,
    pageBuilder: (context, state) => appPage(state, builder()),
  );

  GoRoute feature(
    String path, {
    required String title,
    required String message,
    required IconData icon,
    Widget? action,
  }) => simple(
    path,
    () => AppFeaturePage(
      title: title,
      message: message,
      icon: icon,
      action: action,
    ),
  );

  String publicHome() {
    final roles =
        ref.read(authSessionProvider).asData?.value.profile?.roles ??
        const <UserRole>{};
    final volunteerOnly =
        roles.contains(UserRole.volunteer) && !roles.contains(UserRole.donor);
    return volunteerOnly ? AppRoutes.volunteerHome : AppRoutes.donorHome;
  }

  final router = GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: refresh,
    routes: [
      simple(AppRoutes.splash, () => const SplashPage()),
      simple(AppRoutes.setup, () => const FirebaseSetupPage()),
      simple(AppRoutes.onboarding, () => const OnboardingPage()),
      simple(AppRoutes.login, () => const LoginPage()),
      simple(AppRoutes.register, () => const RegisterPage()),
      simple(AppRoutes.forgotPassword, () => const ForgotPasswordPage()),
      simple(AppRoutes.changePassword, () => const ChangePasswordPage()),
      simple(AppRoutes.sessionError, () => const SessionErrorPage()),
      ShellRoute(
        builder: (context, state, child) => AppNavigationShell(
          isAdmin: false,
          homePath: publicHome(),
          location: state.uri.path,
          child: child,
        ),
        routes: [
          ...ref.read(extraPublicRoutesProvider),
          simple(
            AppRoutes.donorHome,
            () => const HomePage(role: UserRole.donor),
          ),
          simple(
            AppRoutes.volunteerHome,
            () => const HomePage(role: UserRole.volunteer),
          ),
          feature(
            AppRoutes.campaigns,
            title: 'Campagnes solidaires',
            message:
                'Découvrez les initiatives et les besoins soutenus par la communauté.',
            icon: CupertinoIcons.heart,
          ),
          feature(
            AppRoutes.map,
            title: 'Carte solidaire',
            message:
                'Retrouvez les points de collecte et les lieux de distribution.',
            icon: CupertinoIcons.map,
          ),
          feature(
            AppRoutes.actions,
            title: 'Mes actions',
            message: 'Suivez vos engagements, vos missions et vos contributions.',
            icon: CupertinoIcons.checkmark_circle,
          ),
          GoRoute(
            path: AppRoutes.profile,
            pageBuilder: (context, state) => appPage(
              state,
              AppFeaturePage(
                title: 'Mon profil',
                message:
                    'Consultez les informations liées à votre compte et à vos rôles.',
                icon: CupertinoIcons.person,
                action: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FilledButton.icon(
                      onPressed: () => context.push(AppRoutes.changePassword),
                      icon: const Icon(CupertinoIcons.lock_rotation),
                      label: const Text('Modifier mon mot de passe'),
                    ),
                    TextButton.icon(
                      onPressed: () =>
                          context.push('${AppRoutes.onboarding}?review=true'),
                      icon: const Icon(CupertinoIcons.play_circle),
                      label: const Text('Revoir la présentation'),
                    ),
                    const SizedBox(height: AppNavigationShell.actionGap),
                    const SignOutButton(),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      ShellRoute(
        builder: (context, state, child) => AppNavigationShell(
          isAdmin: true,
          location: state.uri.path,
          child: child,
        ),
        routes: [
          ...ref.read(extraAdminRoutesProvider),
          simple(AppRoutes.admin, () => const HomePage(role: UserRole.admin)),
          simple(AppRoutes.adminMenu, () => const AdminMenuPage()),
          feature(
            AppRoutes.adminCampaigns,
            title: 'Campagnes',
            message: 'Gérez les campagnes et leurs besoins.',
            icon: CupertinoIcons.folder,
          ),
          feature(
            AppRoutes.adminNeeds,
            title: 'Besoins et collectes',
            message: 'Suivez les quantités promises, reçues et distribuées.',
            icon: CupertinoIcons.cube_box,
          ),
          feature(
            AppRoutes.adminEngagements,
            title: 'Engagements',
            message: 'Consultez les contributions et les missions bénévoles.',
            icon: CupertinoIcons.person_2,
          ),
          feature(
            AppRoutes.adminLocations,
            title: 'Carte et points de collecte',
            message: 'Gérez les lieux de collecte et de distribution.',
            icon: CupertinoIcons.map,
          ),
          feature(
            AppRoutes.adminPosts,
            title: 'Actualités',
            message: 'Publiez les nouvelles de l’organisation.',
            icon: CupertinoIcons.news,
          ),
          feature(
            AppRoutes.adminUsers,
            title: 'Utilisateurs',
            message: 'Consultez les comptes et leurs accès.',
            icon: CupertinoIcons.person_crop_circle,
          ),
          feature(
            AppRoutes.adminReports,
            title: 'Rapports',
            message: 'Mesurez l’impact réel des initiatives.',
            icon: CupertinoIcons.chart_bar,
          ),
          GoRoute(
            path: AppRoutes.adminSettings,
            pageBuilder: (context, state) => appPage(
              state,
              AppFeaturePage(
                title: 'Paramètres',
                message: 'Paramètres de gestion de la plateforme.',
                icon: CupertinoIcons.gear,
                action: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FilledButton.icon(
                      onPressed: () => context.push(AppRoutes.changePassword),
                      icon: const Icon(CupertinoIcons.lock_rotation),
                      label: const Text('Modifier mon mot de passe'),
                    ),
                    const SizedBox(height: AppNavigationShell.actionGap),
                    const SignOutButton(),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ],
    redirect: (context, state) {
      final path = state.matchedLocation;
      final bootstrap = ref.read(firebaseBootstrapProvider);
      if (!bootstrap.isReady) {
        return path == AppRoutes.setup ? null : AppRoutes.setup;
      }

      final sessionValue = ref.read(authSessionProvider);
      if (sessionValue.isLoading) {
        return path == AppRoutes.splash ? null : AppRoutes.splash;
      }
      if (sessionValue.hasError) {
        return path == AppRoutes.sessionError ? null : AppRoutes.sessionError;
      }

      final session = sessionValue.asData?.value;
      if (session == null) {
        return path == AppRoutes.sessionError ? null : AppRoutes.sessionError;
      }

      if (session.user == null) {
        if (guestPaths.contains(path)) {
          if (path == AppRoutes.onboarding && onboardingStore.isCompleted) {
            return AppRoutes.login;
          }
          return null;
        }
        if (path == AppRoutes.splash) return AppRoutes.onboarding;
        if (path == AppRoutes.sessionError) return AppRoutes.login;
        final from = safeRedirectTarget(state.uri.toString());
        return from == null
            ? AppRoutes.login
            : AppRoutes.loginWithRedirect(from);
      }

      final profile = session.profile;
      if (profile == null) {
        return path == AppRoutes.sessionError ? null : AppRoutes.sessionError;
      }

      final roles = profile.roles;
      final claim = session.hasAdminClaim;
      final reviewingOnboarding =
          path == AppRoutes.onboarding &&
          state.uri.queryParameters['review'] == 'true';
      if (reviewingOnboarding) return null;

      if (path == AppRoutes.splash ||
          guestPaths.contains(path) ||
          path == AppRoutes.sessionError) {
        final from = safeRedirectTarget(state.uri.queryParameters['from']);
        if (from != null &&
            canAccess(Uri.parse(from).path, roles, hasAdminClaim: claim)) {
          return from;
        }
        return landingPath(roles, hasAdminClaim: claim);
      }
      if (canAccess(path, roles, hasAdminClaim: claim)) return null;
      return landingPath(roles, hasAdminClaim: claim);
    },
  );

  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});

class _RouterRefreshNotifier extends ChangeNotifier {
  final Set<ChangeNotifier> _sources = {};

  void listenTo(ChangeNotifier source) {
    if (_sources.add(source)) source.addListener(notifyListeners);
  }

  void refreshRoutes() => notifyListeners();

  @override
  void dispose() {
    for (final source in _sources) {
      source.removeListener(notifyListeners);
    }
    super.dispose();
  }
}
