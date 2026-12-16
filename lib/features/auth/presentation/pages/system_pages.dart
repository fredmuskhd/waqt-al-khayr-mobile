import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/firebase_bootstrap.dart';
import '../../../../core/theme/app_theme.dart';
import '../../data/auth_providers.dart';

class FirebaseSetupPage extends ConsumerWidget {
  const FirebaseSetupPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(firebaseBootstrapProvider);
    final message = state.errorCode == 'unsupported-platform'
        ? 'Cette plateforme ne possède pas encore de configuration Firebase.'
        : 'Firebase n’a pas pu démarrer (${state.errorCode ?? 'erreur inconnue'}). Vérifiez les fichiers de configuration FlutterFire.';

    return _SystemPage(
      icon: CupertinoIcons.cloud,
      title: 'Connexion au service',
      message: message,
      actionLabel: 'Fermer',
      onAction: null,
    );
  }
}

class SessionErrorPage extends ConsumerWidget {
  const SessionErrorPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _SystemPage(
      icon: CupertinoIcons.person_crop_circle_badge_exclam,
      title: 'Session indisponible',
      message:
          'Votre session, votre profil ou vos autorisations n’ont pas pu être confirmés. Déconnectez-vous puis reconnectez-vous.',
      actionLabel: 'Se déconnecter',
      onAction: () async {
        try {
          await ref.read(authRepositoryProvider).signOut();
          if (context.mounted) context.go('/login');
        } on FirebaseAuthException {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('La déconnexion a échoué. Réessayez.'),
              ),
            );
          }
        }
      },
    );
  }
}

class _SystemPage extends StatelessWidget {
  const _SystemPage({
    required this.icon,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE9F5EF),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Icon(icon, color: AppColors.forest, size: 32),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 10),
                  Text(message, textAlign: TextAlign.center),
                  if (onAction != null) ...[
                    const SizedBox(height: 24),
                    FilledButton(onPressed: onAction, child: Text(actionLabel)),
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
