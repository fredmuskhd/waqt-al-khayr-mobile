/// Chemins de navigation de l'application. Les autres modules ajoutent leurs
/// sous-routes (ex. `/campaigns/:id`) via `extraPublicRoutesProvider` et
/// `extraAdminRoutesProvider` sans modifier le routeur.
abstract final class AppRoutes {
  static const splash = '/splash';
  static const setup = '/setup';
  static const onboarding = '/onboarding';
  static const login = '/login';
  static const register = '/register';
  static const forgotPassword = '/forgot-password';
  static const changePassword = '/change-password';
  static const sessionError = '/session-error';

  static const donorHome = '/donor';
  static const volunteerHome = '/volunteer';
  static const campaigns = '/campaigns';
  static const map = '/map';
  static const actions = '/actions';
  static const profile = '/profile';
  static const volunteerMissions = '/volunteer/missions';
  static const commitments = '/commitments';
  static const attendanceQr = '/attendance/qr';
  static const posts = '/posts';
  static const notifications = '/notifications';
  static const favorites = '/favorites';
  static const passport = '/passport';
  static const userPreferences = '/user-preferences';

  static const admin = '/admin';
  static const adminMenu = '/admin/menu';
  static const adminCampaigns = '/admin/campaigns';
  static const adminNeeds = '/admin/needs';
  static const adminEngagements = '/admin/engagements';
  static const adminActions = '/admin/engagements';
  static const adminMap = '/admin/map';
  static const adminAttendanceScan = '/admin/attendance/scan';
  static const adminLocations = '/admin/locations';
  static const adminBeneficiaries = '/admin/beneficiaries';
  static const adminPosts = '/admin/posts';
  static const adminUsers = '/admin/users';
  static const adminReports = '/admin/reports';
  static const adminSettings = '/admin/settings';
  static const adminFavorites = '/admin/favorites';
  static const adminPassport = '/admin/passport';
  static const adminNotifications = '/admin/notifications';
  static const adminProfile = '/admin/profile';
  static const adminUserPreferences = '/admin/user-preferences';
  static const adminAttendance = '/admin/attendance';

  static String loginWithRedirect(String from) =>
      '$login?from=${Uri.encodeQueryComponent(from)}';
}
