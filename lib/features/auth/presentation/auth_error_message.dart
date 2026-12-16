import 'package:firebase_auth/firebase_auth.dart';

abstract final class AuthErrorMessage {
  static String fromFirebase(FirebaseAuthException error) {
    return switch (error.code) {
      'invalid-email' => 'Cette adresse e-mail n’est pas valide.',
      'user-disabled' => 'Ce compte a été désactivé. Contactez l’équipe.',
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' => 'Adresse e-mail ou mot de passe incorrect.',
      'email-already-in-use' => 'Un compte existe déjà avec cette adresse.',
      'weak-password' => 'Choisissez un mot de passe plus robuste.',
      'too-many-requests' =>
        'Trop de tentatives. Réessayez dans quelques minutes.',
      'network-request-failed' =>
        'Connexion impossible. Vérifiez votre réseau.',
      'operation-not-allowed' =>
        'L’inscription par e-mail n’est pas activée dans Firebase.',
      'requires-recent-login' =>
        'Reconnectez-vous avant de modifier votre mot de passe.',
      _ => 'Une erreur d’authentification est survenue. Réessayez.',
    };
  }
}
