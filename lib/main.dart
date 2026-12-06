import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'core/config/firebase_bootstrap.dart';
import 'features/onboarding/data/onboarding_store.dart';
import 'features/needs/presentation/providers/need_contract_overrides.dart';
import 'firebase_options.dart';
import 'app/router.dart';
import 'features/campaigns/campaign_routes.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await SharedPreferences.getInstance();
  final onboardingStore = OnboardingStore(preferences);

  FirebaseBootstrapState bootstrapState;
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    bootstrapState = const FirebaseBootstrapState.ready();
  } on FirebaseException catch (error) {
    bootstrapState = FirebaseBootstrapState.failed(error.code);
  } on UnsupportedError {
    bootstrapState = const FirebaseBootstrapState.failed(
      'unsupported-platform',
    );
  }

  runApp(
    ProviderScope(
      overrides: [
        firebaseBootstrapProvider.overrideWithValue(bootstrapState),
        onboardingStoreProvider.overrideWithValue(onboardingStore),
        ...needsModuleOverrides,
        extraPublicRoutesProvider.overrideWithValue(campaignPublicRoutes),
        extraAdminRoutesProvider.overrideWithValue(campaignAdminRoutes),
      ],
      child: const WaqtAlKhayrApp(),
    ),
  );
}
