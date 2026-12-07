import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';
import '../../auth/data/auth_providers.dart';
import '../../notifications/data/notification_repository.dart';
import '../../notifications/domain/app_notification.dart';
import '../data/user_preferences_repository.dart';
import '../domain/user_preferences.dart';

class UserPreferencesPage extends ConsumerWidget {
  const UserPreferencesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userId = ref.watch(authSessionProvider).asData?.value.user?.uid;
    if (userId == null) {
      return const Scaffold(
        body: Center(
          child: Text('Connectez-vous pour modifier vos préférences.'),
        ),
      );
    }
    final preferences = ref.watch(userPreferencesProvider(userId));
    final notificationPreferences = ref.watch(
      notificationPreferencesProvider(userId),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Préférences personnelles')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Text('Rappels', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: AppSpacing.sm),
          preferences.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stackTrace) => _PreferenceError(
              message: 'Les rappels ne peuvent pas être chargés : $error',
              onRetry: () => ref.invalidate(userPreferencesProvider(userId)),
            ),
            data: (value) => Card(
              child: Column(
                children: [
                  _ReminderSelector(
                    label: 'Avant une mission bénévole',
                    value: value.missionReminderHoursBefore,
                    onChanged: (hours) => _saveReminder(
                      context,
                      ref,
                      userId,
                      value.copyWith(missionHours: hours),
                    ),
                  ),
                  const Divider(height: 1),
                  _ReminderSelector(
                    label: 'Avant la fin d’une campagne',
                    value: value.campaignReminderHoursBefore,
                    onChanged: (hours) => _saveReminder(
                      context,
                      ref,
                      userId,
                      value.copyWith(campaignHours: hours),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Notifications',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: AppSpacing.sm),
          notificationPreferences.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stackTrace) => _PreferenceError(
              message:
                  'Les notifications ne peuvent pas être chargées : $error',
              onRetry: () =>
                  ref.invalidate(notificationPreferencesProvider(userId)),
            ),
            data: (value) => Card(
              child: Column(
                children: [
                  for (final category in NotificationCategory.values)
                    SwitchListTile(
                      title: Text(category.label),
                      value: value.isEnabled(category),
                      onChanged: (enabled) async {
                        final updated = switch (category) {
                          NotificationCategory.engagement => value.copyWith(
                            engagement: enabled,
                          ),
                          NotificationCategory.campaign => value.copyWith(
                            campaign: enabled,
                          ),
                          NotificationCategory.news => value.copyWith(
                            news: enabled,
                          ),
                          NotificationCategory.reminder => value.copyWith(
                            reminder: enabled,
                          ),
                        };
                        try {
                          await ref
                              .read(notificationRepositoryProvider)
                              .savePreferences(userId, updated);
                        } on FirebaseException catch (error) {
                          if (context.mounted) {
                            _message(
                              context,
                              'Enregistrement impossible : ${error.message}',
                            );
                          }
                        }
                      },
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton.tonalIcon(
            onPressed: () async {
              try {
                final enabled = await ref
                    .read(localNotificationServiceProvider)
                    .requestPermission();
                if (context.mounted) {
                  _message(
                    context,
                    enabled
                        ? 'Les notifications locales sont autorisées.'
                        : 'Les notifications sont refusées dans les réglages de l’appareil.',
                  );
                }
              } on PlatformException catch (error) {
                if (context.mounted) {
                  _message(
                    context,
                    'Autorisation impossible : ${error.message}',
                  );
                }
              }
            },
            icon: const Icon(CupertinoIcons.bell),
            label: const Text('Autoriser les notifications de l’appareil'),
          ),
        ],
      ),
    );
  }

  Future<void> _saveReminder(
    BuildContext context,
    WidgetRef ref,
    String userId,
    UserPreferences preferences,
  ) async {
    try {
      await ref
          .read(userPreferencesRepositoryProvider)
          .save(userId, preferences);
    } on FirebaseException catch (error) {
      if (context.mounted) {
        _message(context, 'Enregistrement impossible : ${error.message}');
      }
    }
  }

  void _message(BuildContext context, String value) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }
}

class _ReminderSelector extends StatelessWidget {
  const _ReminderSelector({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(label),
      trailing: DropdownButton<int>(
        value: value,
        items: const [
          DropdownMenuItem(value: 1, child: Text('1 h')),
          DropdownMenuItem(value: 2, child: Text('2 h')),
          DropdownMenuItem(value: 6, child: Text('6 h')),
          DropdownMenuItem(value: 12, child: Text('12 h')),
          DropdownMenuItem(value: 24, child: Text('24 h')),
          DropdownMenuItem(value: 48, child: Text('48 h')),
        ],
        onChanged: (hours) {
          if (hours != null) onChanged(hours);
        },
      ),
    );
  }
}

class _PreferenceError extends StatelessWidget {
  const _PreferenceError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        title: Text(message),
        trailing: IconButton(
          onPressed: onRetry,
          icon: const Icon(CupertinoIcons.refresh),
        ),
      ),
    );
  }
}

extension on UserPreferences {
  UserPreferences copyWith({int? missionHours, int? campaignHours}) =>
      UserPreferences(
        missionReminderHoursBefore: missionHours ?? missionReminderHoursBefore,
        campaignReminderHoursBefore:
            campaignHours ?? campaignReminderHoursBefore,
      );
}
