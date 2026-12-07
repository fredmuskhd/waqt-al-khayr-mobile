import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waqt_al_khayr_mobile/app/route_access.dart';
import 'package:waqt_al_khayr_mobile/app/routes.dart';
import 'package:waqt_al_khayr_mobile/core/database/app_database.dart';
import 'package:waqt_al_khayr_mobile/core/database/backup_service.dart';
import 'package:waqt_al_khayr_mobile/features/auth/domain/user_profile.dart';

void main() {
  test('generateUuid produit des UUID v4 uniques', () {
    final pattern = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    );
    final ids = {for (var i = 0; i < 200; i++) generateUuid(Random(i))};
    expect(ids, hasLength(200));
    expect(ids.every(pattern.hasMatch), isTrue);
  });

  test('la sauvegarde conserve dates et coordonnées', () {
    final source = {
      'createdAt': Timestamp.fromDate(DateTime.utc(2026, 5, 1, 10)),
      'position': const GeoPoint(33.25, -8.5),
      'tags': ['a', 'b'],
      'nested': {'n': 3},
    };
    final decoded = BackupService.decodeValue(
      BackupService.encodeValue(source),
    )! as Map<String, dynamic>;
    expect(decoded['createdAt'], source['createdAt']);
    expect(decoded['position'], source['position']);
    expect(decoded['tags'], ['a', 'b']);
    expect(decoded['nested'], {'n': 3});
  });

  group('contrôle d’accès', () {
    test('espace admin réservé au rôle admin avec revendication', () {
      expect(
        canAccess('/admin/users', {UserRole.admin}, hasAdminClaim: true),
        isTrue,
      );
      expect(
        canAccess('/admin', {UserRole.admin}, hasAdminClaim: false),
        isFalse,
      );
      expect(
        canAccess('/admin', {UserRole.donor}, hasAdminClaim: true),
        isFalse,
      );
    });

    test('espace public pour donateurs et bénévoles, sous-routes incluses', () {
      expect(
        canAccess('/campaigns/42', {UserRole.volunteer}, hasAdminClaim: false),
        isTrue,
      );
      expect(
        canAccess('/campaigns', {UserRole.admin}, hasAdminClaim: true),
        isFalse,
      );
      expect(
        canAccess('/inconnu', {UserRole.donor}, hasAdminClaim: false),
        isFalse,
      );
    });

    test('modules personnels accessibles aux utilisateurs et réservés aux admins', () {
      for (final path in [
        AppRoutes.map,
        AppRoutes.posts,
        AppRoutes.notifications,
        AppRoutes.profile,
        AppRoutes.favorites,
        AppRoutes.passport,
        AppRoutes.userPreferences,
      ]) {
        expect(
          canAccess(path, {UserRole.donor}, hasAdminClaim: false),
          isTrue,
          reason: '$path doit être accessible à un donateur',
        );
      }
      expect(
        canAccess(
          AppRoutes.adminNotifications,
          {UserRole.donor},
          hasAdminClaim: true,
        ),
        isFalse,
      );
      expect(
        canAccess(
          AppRoutes.adminNotifications,
          {UserRole.admin},
          hasAdminClaim: false,
        ),
        isFalse,
      );
    });

    test('redirection selon le rôle', () {
      expect(landingPath({UserRole.admin}, hasAdminClaim: true), '/admin');
      expect(landingPath({UserRole.admin}, hasAdminClaim: false), '/session-error');
      expect(landingPath({UserRole.volunteer}, hasAdminClaim: false), '/volunteer');
      expect(
        landingPath({UserRole.donor, UserRole.volunteer}, hasAdminClaim: false),
        '/donor',
      );
    });

    test('safeRedirectTarget refuse les cibles dangereuses', () {
      expect(safeRedirectTarget('/campaigns/7'), '/campaigns/7');
      expect(safeRedirectTarget('https://evil.example'), isNull);
      expect(safeRedirectTarget('//evil.example'), isNull);
      expect(safeRedirectTarget('/login'), isNull);
      expect(safeRedirectTarget(null), isNull);
    });
  });
}
