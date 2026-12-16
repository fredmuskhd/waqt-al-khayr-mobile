import 'package:go_router/go_router.dart';

import '../features/actions/presentation/actions_page.dart';
import '../features/attendance/presentation/attendance_page.dart';
import '../features/attendance/presentation/attendance_qr_page.dart';
import '../features/attendance/presentation/attendance_scanner_page.dart';
import '../features/badges/presentation/solidarity_passport_page.dart';
import '../features/beneficiaries/presentation/beneficiaries_page.dart';
import '../features/commitments/presentation/commitment_details_page.dart';
import '../features/commitments/presentation/commitments_page.dart';
import '../features/favorites/presentation/favorites_page.dart';
import '../features/locations/presentation/locations_page.dart';
import '../features/map/presentation/map_page.dart';
import '../features/notifications/presentation/notifications_page.dart';
import '../features/posts/presentation/post_detail_page.dart';
import '../features/posts/presentation/posts_page.dart';
import '../features/profile/presentation/profile_page.dart';
import '../features/reports/presentation/reports_page.dart';
import '../features/user_preferences/presentation/user_preferences_page.dart';
import '../features/users/presentation/users_page.dart';
import '../features/volunteers/presentation/volunteer_slot_details_page.dart';
import '../features/volunteers/presentation/volunteers_page.dart';
import 'routes.dart';

final List<RouteBase> modulePublicRoutes = [
  GoRoute(
    path: AppRoutes.actions,
    builder: (context, state) => const ActionsPage(),
  ),
  GoRoute(
    path: AppRoutes.volunteerMissions,
    builder: (context, state) => const VolunteersPage(),
    routes: [
      GoRoute(
        path: ':slotId',
        builder: (context, state) => VolunteerSlotDetailsPage(
          slotId: state.pathParameters['slotId']!,
        ),
      ),
    ],
  ),
  GoRoute(
    path: '${AppRoutes.commitments}/:commitmentId',
    builder: (context, state) => CommitmentDetailsPage(
      commitmentId: state.pathParameters['commitmentId']!,
    ),
  ),
  GoRoute(
    path: '${AppRoutes.attendanceQr}/:commitmentId',
    builder: (context, state) => AttendanceQrPage(
      commitmentId: state.pathParameters['commitmentId']!,
    ),
  ),
  GoRoute(
    path: AppRoutes.map,
    builder: (context, state) =>
        MapPage(campaignId: state.uri.queryParameters['campaign']),
  ),
  GoRoute(
    path: AppRoutes.posts,
    builder: (context, state) => const PostsPage(manage: false),
    routes: [
      GoRoute(
        path: ':postId',
        builder: (context, state) => PostDetailPage(
          postId: state.pathParameters['postId']!,
        ),
      ),
    ],
  ),
  GoRoute(
    path: AppRoutes.notifications,
    builder: (context, state) => const NotificationsPage(),
  ),
  GoRoute(
    path: AppRoutes.profile,
    builder: (context, state) => const ProfilePage(),
  ),
  GoRoute(
    path: AppRoutes.favorites,
    builder: (context, state) => const FavoritesPage(),
    routes: [
      GoRoute(
        path: 'add',
        builder: (context, state) => const FavoriteCampaignPickerPage(),
      ),
    ],
  ),
  GoRoute(
    path: AppRoutes.passport,
    builder: (context, state) => const SolidarityPassportPage(),
  ),
  GoRoute(
    path: AppRoutes.userPreferences,
    builder: (context, state) => const UserPreferencesPage(),
  ),
];

final List<RouteBase> moduleAdminRoutes = [
  GoRoute(
    path: AppRoutes.adminUsers,
    builder: (context, state) => const UsersPage(),
  ),
  GoRoute(
    path: AppRoutes.adminEngagements,
    builder: (context, state) => const CommitmentsPage(),
  ),
  GoRoute(
    path: AppRoutes.adminAttendanceScan,
    builder: (context, state) => const AttendanceScannerPage(),
  ),
  GoRoute(
    path: '${AppRoutes.adminAttendance}/:commitmentId',
    builder: (context, state) => AttendancePage(
      commitmentId: state.pathParameters['commitmentId']!,
    ),
  ),
  GoRoute(
    path: AppRoutes.adminMap,
    builder: (context, state) =>
        MapPage(campaignId: state.uri.queryParameters['campaign']),
  ),
  GoRoute(
    path: AppRoutes.adminLocations,
    builder: (context, state) => const LocationsPage(),
  ),
  GoRoute(
    path: AppRoutes.adminBeneficiaries,
    builder: (context, state) => const BeneficiariesPage(),
  ),
  GoRoute(
    path: AppRoutes.adminPosts,
    builder: (context, state) => const PostsPage(manage: true),
    routes: [
      GoRoute(
        path: ':postId',
        builder: (context, state) => PostDetailPage(
          postId: state.pathParameters['postId']!,
          manage: true,
        ),
      ),
    ],
  ),
  GoRoute(
    path: AppRoutes.adminNotifications,
    builder: (context, state) => const NotificationsPage(),
  ),
  GoRoute(
    path: AppRoutes.adminProfile,
    builder: (context, state) => const ProfilePage(),
  ),
  GoRoute(
    path: AppRoutes.adminFavorites,
    builder: (context, state) => const FavoritesPage(isAdmin: true),
    routes: [
      GoRoute(
        path: 'add',
        builder: (context, state) => const FavoriteCampaignPickerPage(),
      ),
    ],
  ),
  GoRoute(
    path: AppRoutes.adminPassport,
    builder: (context, state) => const SolidarityPassportPage(),
  ),
  GoRoute(
    path: AppRoutes.adminUserPreferences,
    builder: (context, state) => const UserPreferencesPage(),
  ),
  GoRoute(
    path: AppRoutes.adminReports,
    builder: (context, state) => const ReportsPage(),
  ),
  GoRoute(
    path: '${AppRoutes.adminEngagements}/:commitmentId',
    builder: (context, state) => CommitmentDetailsPage(
      commitmentId: state.pathParameters['commitmentId']!,
      isAdmin: true,
    ),
  ),
];
