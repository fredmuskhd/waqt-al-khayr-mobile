import '../features/auth/domain/user_profile.dart';
import 'routes.dart';

const guestPaths = {
  AppRoutes.onboarding,
  AppRoutes.login,
  AppRoutes.register,
  AppRoutes.forgotPassword,
};

const _systemPaths = {
  AppRoutes.splash,
  AppRoutes.setup,
  AppRoutes.sessionError,
};

const _userRoots = {
  AppRoutes.donorHome,
  AppRoutes.volunteerHome,
  AppRoutes.campaigns,
  AppRoutes.map,
  AppRoutes.actions,
  AppRoutes.profile,
  AppRoutes.volunteerMissions,
  AppRoutes.commitments,
  AppRoutes.attendanceQr,
  AppRoutes.posts,
  AppRoutes.notifications,
  AppRoutes.favorites,
  AppRoutes.passport,
  AppRoutes.userPreferences,
};

bool _isUnder(String path, String root) =>
    path == root || path.startsWith('$root/');

String landingPath(Set<UserRole> roles, {required bool hasAdminClaim}) {
  if (roles.contains(UserRole.admin) && hasAdminClaim) return AppRoutes.admin;
  if (roles.contains(UserRole.donor)) return AppRoutes.donorHome;
  if (roles.contains(UserRole.volunteer)) return AppRoutes.volunteerHome;
  return AppRoutes.sessionError;
}

/// Autorisation d'accès à une page selon les rôles. L'espace administrateur
/// exige le rôle `admin` ET la revendication `admin` du jeton Firebase.
bool canAccess(
  String path,
  Set<UserRole> roles, {
  required bool hasAdminClaim,
}) {
  if (path == AppRoutes.changePassword) return true;
  if (_isUnder(path, AppRoutes.admin)) {
    return roles.contains(UserRole.admin) && hasAdminClaim;
  }
  if (_userRoots.any((root) => _isUnder(path, root))) {
    return roles.contains(UserRole.donor) ||
        roles.contains(UserRole.volunteer);
  }
  return false;
}

/// Valide le paramètre `from` (redirection après connexion) : uniquement un
/// chemin interne, jamais une URL externe ni une page d'authentification.
String? safeRedirectTarget(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  if (!raw.startsWith('/') || raw.startsWith('//') || raw.contains('\\')) {
    return null;
  }
  final uri = Uri.tryParse(raw);
  if (uri == null || uri.hasScheme || uri.hasAuthority) return null;
  if (guestPaths.contains(uri.path) || _systemPaths.contains(uri.path)) {
    return null;
  }
  return raw;
}
