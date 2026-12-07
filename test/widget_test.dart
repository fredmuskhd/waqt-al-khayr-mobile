import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waqt_al_khayr_mobile/app/app.dart';
import 'package:waqt_al_khayr_mobile/app/navigation_shell.dart';
import 'package:waqt_al_khayr_mobile/core/config/firebase_bootstrap.dart';
import 'package:waqt_al_khayr_mobile/features/auth/data/auth_providers.dart';
import 'package:waqt_al_khayr_mobile/features/auth/data/auth_repository.dart';
import 'package:waqt_al_khayr_mobile/features/auth/domain/user_profile.dart';
import 'package:waqt_al_khayr_mobile/features/onboarding/data/onboarding_store.dart';
import 'package:waqt_al_khayr_mobile/firebase_options.dart';

void main() {
  test('generated Firebase options are available for supported platforms', () {
    final options = [
      DefaultFirebaseOptions.android,
      DefaultFirebaseOptions.ios,
      DefaultFirebaseOptions.macos,
      DefaultFirebaseOptions.web,
      DefaultFirebaseOptions.windows,
    ];

    expect(options, hasLength(5));
    for (final platformOptions in options) {
      expect(platformOptions.projectId, isNotEmpty);
      expect(platformOptions.apiKey, isNotEmpty);
      expect(platformOptions.appId, isNotEmpty);
    }
  });

  test('profile retains multiple self-service roles', () {
    final profile = UserProfile.fromMap('user-1', {
      'displayName': 'Amina Noor',
      'email': 'amina@example.com',
      'phoneNumber': '+212600000000',
      'roles': ['donor', 'volunteer'],
    });

    expect(profile.roles, {UserRole.donor, UserRole.volunteer});
    expect(profile.displayName, 'Amina Noor');
  });

  test('profile parses and serializes an optional cover photo URL', () {
    final profile = UserProfile.fromMap('user-1', {
      'displayName': 'Amina Noor',
      'email': 'amina@example.com',
      'phoneNumber': '+212600000000',
      'roles': ['donor'],
      'coverPhotoUrl': 'https://example.com/cover.jpg',
    });

    expect(profile.coverPhotoUrl, 'https://example.com/cover.jpg');
    expect(profile.toMap()['coverPhotoUrl'], 'https://example.com/cover.jpg');
  });

  test('profile rejects unknown role values instead of granting access', () {
    expect(
      () => UserProfile.fromMap('user-1', {
        'displayName': 'Amina Noor',
        'email': 'amina@example.com',
        'phoneNumber': '+212600000000',
        'roles': ['superuser'],
      }),
      throwsFormatException,
    );
  });

  testWidgets('Firebase initialization errors have a clear startup screen', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseBootstrapProvider.overrideWithValue(
            const FirebaseBootstrapState.failed('invalid-options'),
          ),
        ],
        child: const WaqtAlKhayrApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Connexion au service'), findsOneWidget);
    expect(find.textContaining('invalid-options'), findsOneWidget);
  });

  testWidgets('onboarding is skipped after its completion is saved', (
    tester,
  ) async {
    final onboardingStore = OnboardingStore(null);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseBootstrapProvider.overrideWithValue(
            const FirebaseBootstrapState.ready(),
          ),
          onboardingStoreProvider.overrideWithValue(onboardingStore),
          authSessionProvider.overrideWith(
            (ref) => Stream.value(const AuthSession.signedOut()),
          ),
        ],
        child: const WaqtAlKhayrApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Des initiatives près de vous'), findsOneWidget);

    await tester.tap(find.text('Passer'));
    await tester.pumpAndSettle();
    expect(find.text('Ravi de vous revoir'), findsOneWidget);
  });

  testWidgets('public navigation exposes its five product sections', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: const AppNavigationShell(
          isAdmin: false,
          location: '/campaigns',
          child: Center(child: Text('campaign route')),
        ),
      ),
    );

    expect(find.text('Accueil'), findsOneWidget);
    expect(find.text('Campagnes'), findsOneWidget);
    expect(find.text('Carte'), findsOneWidget);
    expect(find.text('Mes actions'), findsOneWidget);
    expect(find.text('Profil'), findsOneWidget);
  });

  testWidgets('admin navigation exposes its separate management sections', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: const AppNavigationShell(
          isAdmin: true,
          location: '/admin',
          child: Center(child: Text('admin route')),
        ),
      ),
    );

    expect(find.text('Tableau'), findsOneWidget);
    expect(find.text('Campagnes'), findsOneWidget);
    expect(find.text('Engagements'), findsOneWidget);
    expect(find.text('Utilisateurs'), findsOneWidget);
    expect(find.text('Paramètres'), findsOneWidget);
  });
}
