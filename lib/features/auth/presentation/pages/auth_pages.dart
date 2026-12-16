import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../data/auth_providers.dart';
import '../../domain/user_profile.dart';
import '../auth_error_message.dart';
import '../auth_shell.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  bool _obscurePassword = true;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .signIn(email: _email.text, password: _password.text);
    } on FirebaseAuthException catch (error) {
      if (mounted) {
        setState(() => _error = AuthErrorMessage.fromFirebase(error));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthShell(
      title: 'Ravi de vous revoir',
      subtitle: 'Connectez-vous pour continuer à faire le bien.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppTextField(
              controller: _email,
              label: 'Adresse e-mail',
              hint: 'nom@exemple.com',
              icon: CupertinoIcons.mail,
              keyboardType: TextInputType.emailAddress,
              validator: _validateEmail,
            ),
            const SizedBox(height: 16),
            AppTextField(
              controller: _password,
              label: 'Mot de passe',
              hint: 'Votre mot de passe',
              icon: CupertinoIcons.lock,
              obscureText: _obscurePassword,
              suffix: IconButton(
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
                icon: Icon(
                  _obscurePassword
                      ? CupertinoIcons.eye
                      : CupertinoIcons.eye_slash,
                ),
              ),
              validator: (value) => value == null || value.isEmpty
                  ? 'Saisissez votre mot de passe.'
                  : null,
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => context.go('/forgot-password'),
                child: const Text('Mot de passe oublié ?'),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              _ErrorBanner(message: _error!),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _loading ? null : _submit,
              child: _loading
                  ? const SizedBox(
                      width: 21,
                      height: 21,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Se connecter'),
            ),
            const SizedBox(height: 20),
            Center(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text('Nouveau sur Waqt Al Khayr ?'),
                  TextButton(
                    onPressed: () => context.go('/register'),
                    child: const Text('Créer un compte'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class RegisterPage extends ConsumerStatefulWidget {
  const RegisterPage({super.key});

  @override
  ConsumerState<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends ConsumerState<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  final Set<UserRole> _roles = {UserRole.donor};
  bool _loading = false;
  bool _obscurePassword = true;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .register(
            displayName: _name.text,
            email: _email.text,
            phoneNumber: _phone.text,
            password: _password.text,
            roles: _roles,
          );
    } on FirebaseAuthException catch (error) {
      if (mounted) {
        setState(() => _error = AuthErrorMessage.fromFirebase(error));
      }
    } on FirebaseException catch (error) {
      if (mounted) {
        setState(() {
          _error = error.code == 'permission-denied'
              ? 'Le profil n’a pas pu être enregistré. Vérifiez les règles Firestore.'
              : 'Le profil n’a pas pu être enregistré. Vérifiez votre connexion.';
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthShell(
      title: 'Rejoignez le mouvement',
      subtitle: 'Un petit geste peut changer beaucoup de choses.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppTextField(
              controller: _name,
              label: 'Nom complet',
              hint: 'Votre nom',
              icon: CupertinoIcons.person,
              textCapitalization: TextCapitalization.words,
              validator: (value) => value == null || value.trim().length < 2
                  ? 'Saisissez votre nom complet.'
                  : null,
            ),
            const SizedBox(height: 14),
            AppTextField(
              controller: _email,
              label: 'Adresse e-mail',
              hint: 'nom@exemple.com',
              icon: CupertinoIcons.mail,
              keyboardType: TextInputType.emailAddress,
              validator: _validateEmail,
            ),
            const SizedBox(height: 14),
            AppTextField(
              controller: _phone,
              label: 'Téléphone',
              hint: '+212 6 00 00 00 00',
              icon: CupertinoIcons.phone,
              keyboardType: TextInputType.phone,
              validator: (value) => value == null || value.trim().length < 6
                  ? 'Saisissez un numéro de téléphone valide.'
                  : null,
            ),
            const SizedBox(height: 20),
            Text(
              'Je souhaite participer comme',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: UserRole.values
                  .where((role) => role != UserRole.admin)
                  .map(
                    (role) => FilterChip(
                      selected: _roles.contains(role),
                      label: Text(role.label),
                      avatar: Icon(
                        role == UserRole.donor
                            ? CupertinoIcons.heart
                            : CupertinoIcons.hand_raised,
                        size: 17,
                      ),
                      onSelected: (selected) {
                        setState(() {
                          if (selected) {
                            _roles.add(role);
                          } else if (_roles.length > 1) {
                            _roles.remove(role);
                          }
                        });
                      },
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 14),
            AppTextField(
              controller: _password,
              label: 'Mot de passe',
              hint: 'Au moins 8 caractères',
              icon: CupertinoIcons.lock,
              obscureText: _obscurePassword,
              suffix: IconButton(
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
                icon: Icon(
                  _obscurePassword
                      ? CupertinoIcons.eye
                      : CupertinoIcons.eye_slash,
                ),
              ),
              validator: (value) => value == null || value.length < 8
                  ? 'Choisissez au moins 8 caractères.'
                  : null,
            ),
            const SizedBox(height: 14),
            AppTextField(
              controller: _confirmation,
              label: 'Confirmer le mot de passe',
              hint: 'Répétez votre mot de passe',
              icon: CupertinoIcons.lock_shield,
              obscureText: _obscurePassword,
              validator: (value) => value != _password.text
                  ? 'Les mots de passe ne correspondent pas.'
                  : null,
            ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              _ErrorBanner(message: _error!),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _loading ? null : _submit,
              child: _loading
                  ? const SizedBox(
                      width: 21,
                      height: 21,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Créer mon compte'),
            ),
            const SizedBox(height: 16),
            Center(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text('Vous avez déjà un compte ?'),
                  TextButton(
                    onPressed: () => context.go('/login'),
                    child: const Text('Se connecter'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ForgotPasswordPage extends ConsumerStatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  ConsumerState<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends ConsumerState<ForgotPasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _loading = false;
  String? _error;
  bool _sent = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .sendPasswordResetEmail(_email.text);
      if (mounted) setState(() => _sent = true);
    } on FirebaseAuthException catch (error) {
      if (mounted) {
        setState(() => _error = AuthErrorMessage.fromFirebase(error));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthShell(
      title: _sent ? 'Consultez votre boîte mail' : 'Mot de passe oublié ?',
      subtitle: _sent
          ? 'Si un compte est associé à cette adresse, vous recevrez un lien de réinitialisation.'
          : 'Nous vous enverrons un lien sécurisé pour choisir un nouveau mot de passe.',
      child: _sent
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _SuccessBanner(
                  message: 'La demande de réinitialisation a été envoyée.',
                ),
                const SizedBox(height: 22),
                FilledButton(
                  onPressed: () => context.go('/login'),
                  child: const Text('Retour à la connexion'),
                ),
              ],
            )
          : Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppTextField(
                    controller: _email,
                    label: 'Adresse e-mail',
                    hint: 'nom@exemple.com',
                    icon: CupertinoIcons.mail,
                    keyboardType: TextInputType.emailAddress,
                    validator: _validateEmail,
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    _ErrorBanner(message: _error!),
                  ],
                  const SizedBox(height: 22),
                  FilledButton(
                    onPressed: _loading ? null : _submit,
                    child: _loading
                        ? const SizedBox(
                            width: 21,
                            height: 21,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Envoyer le lien'),
                  ),
                  TextButton(
                    onPressed: () => context.go('/login'),
                    child: const Text('Retour à la connexion'),
                  ),
                ],
              ),
            ),
    );
  }
}

class ChangePasswordPage extends ConsumerStatefulWidget {
  const ChangePasswordPage({super.key});

  @override
  ConsumerState<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends ConsumerState<ChangePasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _currentPassword = TextEditingController();
  final _newPassword = TextEditingController();
  final _confirmation = TextEditingController();
  bool _loading = false;
  bool _obscurePassword = true;
  String? _error;

  @override
  void dispose() {
    _currentPassword.dispose();
    _newPassword.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .changePassword(
            currentPassword: _currentPassword.text,
            newPassword: _newPassword.text,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Votre mot de passe a été modifié.')),
        );
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/profile');
        }
      }
    } on FirebaseAuthException catch (error) {
      if (mounted) {
        setState(() => _error = AuthErrorMessage.fromFirebase(error));
      }
    } on StateError {
      if (mounted) {
        setState(() => _error = 'Reconnectez-vous puis réessayez.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthShell(
      title: 'Modifier le mot de passe',
      subtitle:
          'Confirmez votre mot de passe actuel avant d’en choisir un nouveau.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppTextField(
              controller: _currentPassword,
              label: 'Mot de passe actuel',
              hint: 'Votre mot de passe actuel',
              icon: CupertinoIcons.lock,
              obscureText: _obscurePassword,
              validator: (value) => value == null || value.isEmpty
                  ? 'Saisissez votre mot de passe actuel.'
                  : null,
            ),
            const SizedBox(height: 14),
            AppTextField(
              controller: _newPassword,
              label: 'Nouveau mot de passe',
              hint: 'Au moins 8 caractères',
              icon: CupertinoIcons.lock,
              obscureText: _obscurePassword,
              validator: (value) => value == null || value.length < 8
                  ? 'Choisissez au moins 8 caractères.'
                  : null,
            ),
            const SizedBox(height: 14),
            AppTextField(
              controller: _confirmation,
              label: 'Confirmer le nouveau mot de passe',
              hint: 'Répétez le nouveau mot de passe',
              icon: CupertinoIcons.lock_shield,
              obscureText: _obscurePassword,
              validator: (value) => value != _newPassword.text
                  ? 'Les mots de passe ne correspondent pas.'
                  : null,
              suffix: IconButton(
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
                icon: Icon(
                  _obscurePassword
                      ? CupertinoIcons.eye
                      : CupertinoIcons.eye_slash,
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              _ErrorBanner(message: _error!),
            ],
            const SizedBox(height: 22),
            FilledButton(
              onPressed: _loading ? null : _submit,
              child: _loading
                  ? const SizedBox(
                      width: 21,
                      height: 21,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Enregistrer le nouveau mot de passe'),
            ),
          ],
        ),
      ),
    );
  }
}

String? _validateEmail(String? value) {
  final email = value?.trim() ?? '';
  if (email.isEmpty) return 'Saisissez votre adresse e-mail.';
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
    return 'Saisissez une adresse e-mail valide.';
  }
  return null;
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFEEEE),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        message,
        style: const TextStyle(color: AppColors.error, height: 1.4),
      ),
    );
  }
}

class _SuccessBanner extends StatelessWidget {
  const _SuccessBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFE9F5EF),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(message, style: const TextStyle(color: AppColors.forest)),
    );
  }
}
