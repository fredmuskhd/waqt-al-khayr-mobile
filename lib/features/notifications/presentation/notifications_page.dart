import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../auth/data/auth_providers.dart';
import '../data/notification_repository.dart';
import '../domain/app_notification.dart';

class NotificationsPage extends ConsumerStatefulWidget {
  const NotificationsPage({super.key});

  @override
  ConsumerState<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends ConsumerState<NotificationsPage> {
  NotificationCategory? _filter;

  @override
  Widget build(BuildContext context) {
    final userId = ref.watch(authSessionProvider).asData?.value.user?.uid;
    if (userId == null) {
      return const Scaffold(
        body: Center(
          child: Text('Connectez-vous pour consulter vos notifications.'),
        ),
      );
    }

    final notifications = ref.watch(userNotificationsProvider(userId));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          IconButton(
            tooltip: 'Préférences',
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              showDragHandle: true,
              builder: (_) => _NotificationPreferencesSheet(userId: userId),
            ),
            icon: const Icon(CupertinoIcons.gear),
          ),
        ],
      ),
      body: notifications.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Les notifications ne peuvent pas être chargées.'),
              TextButton(
                onPressed: () =>
                    ref.invalidate(userNotificationsProvider(userId)),
                child: const Text('Réessayer'),
              ),
            ],
          ),
        ),
        data: (items) {
          final now = DateTime.now();
          final available = items
              .where((item) => item.isDueAt(now))
              .toList(growable: false);
          final visible = available
              .where((item) => _filter == null || item.category == _filter)
              .toList(growable: false);
          final unreadCount = available.where((item) => !item.isRead).length;
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  0,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        unreadCount == 0
                            ? 'Tout est à jour'
                            : '$unreadCount notification${unreadCount == 1 ? '' : 's'} non lue${unreadCount == 1 ? '' : 's'}',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                    if (unreadCount > 0)
                      TextButton(
                        onPressed: () => _markAllRead(userId),
                        child: const Text('Tout marquer comme lu'),
                      ),
                    if (available.isNotEmpty)
                      PopupMenuButton<String>(
                        tooltip: 'Gérer les notifications',
                        onSelected: (value) {
                          if (value == 'clear') _confirmClear(userId);
                        },
                        itemBuilder: (context) => const [
                          PopupMenuItem(
                            value: 'clear',
                            child: Text('Tout supprimer'),
                          ),
                        ],
                        icon: const Icon(CupertinoIcons.ellipsis),
                      ),
                  ],
                ),
              ),
              _NotificationFilters(
                selected: _filter,
                onSelected: (filter) => setState(() => _filter = filter),
              ),
              Expanded(
                child: visible.isEmpty
                    ? _NotificationsEmpty(
                        hasNotifications: available.isNotEmpty,
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.md,
                          AppSpacing.sm,
                          AppSpacing.md,
                          AppSpacing.xl,
                        ),
                        itemCount: visible.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, index) => _NotificationCard(
                          notification: visible[index],
                          onTap: () => _openNotification(visible[index]),
                          onDelete: () => _delete(visible[index]),
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _openNotification(AppNotification notification) async {
    try {
      if (!notification.isRead) {
        await ref
            .read(notificationRepositoryProvider)
            .markAsRead(notification.id);
      }
      if (notification.route != null && mounted) {
        context.push(notification.route!);
      }
    } on FirebaseException catch (error) {
      _showMessage('Impossible de mettre à jour : ${error.message}');
    } on PlatformException catch (error) {
      _showMessage('Notification locale indisponible : ${error.message}');
    }
  }

  Future<void> _delete(AppNotification notification) async {
    try {
      await ref.read(notificationRepositoryProvider).delete(notification.id);
    } on FirebaseException catch (error) {
      _showMessage('Suppression impossible : ${error.message}');
    } on PlatformException catch (error) {
      _showMessage('Suppression impossible : ${error.message}');
    }
  }

  Future<void> _markAllRead(String userId) async {
    try {
      await ref.read(notificationRepositoryProvider).markAllAsRead(userId);
    } on FirebaseException catch (error) {
      _showMessage('Mise à jour impossible : ${error.message}');
    } on PlatformException catch (error) {
      _showMessage('Mise à jour impossible : ${error.message}');
    }
  }

  Future<void> _confirmClear(String userId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer toutes les notifications ?'),
        content: const Text('Cette action ne peut pas être annulée.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Tout supprimer'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(notificationRepositoryProvider).deleteAll(userId);
    } on FirebaseException catch (error) {
      _showMessage('Suppression impossible : ${error.message}');
    } on PlatformException catch (error) {
      _showMessage('Suppression impossible : ${error.message}');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }
}

class _NotificationFilters extends StatelessWidget {
  const _NotificationFilters({
    required this.selected,
    required this.onSelected,
  });

  final NotificationCategory? selected;
  final ValueChanged<NotificationCategory?> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: [
          _NotificationFilterChip(
            label: 'Toutes',
            selected: selected == null,
            onTap: () => onSelected(null),
          ),
          for (final category in NotificationCategory.values) ...[
            const SizedBox(width: AppSpacing.sm),
            _NotificationFilterChip(
              label: category.label,
              selected: selected == category,
              onTap: () => onSelected(category),
            ),
          ],
        ],
      ),
    );
  }
}

class _NotificationFilterChip extends StatelessWidget {
  const _NotificationFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: AppColors.forest,
      labelStyle: TextStyle(color: selected ? Colors.white : AppColors.ink),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({
    required this.notification,
    required this.onTap,
    required this.onDelete,
  });

  final AppNotification notification;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: notification.isRead ? Colors.white : const Color(0xFFF1F8F3),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.lg),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFE1EFE7),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  _iconFor(notification.category),
                  color: AppColors.forest,
                  size: 21,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            notification.title,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        if (!notification.isRead)
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: AppColors.green,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      notification.body,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${notification.category.label} · ${_formatDate(notification.createdAt)}',
                      style: Theme.of(
                        context,
                      ).textTheme.bodyMedium?.copyWith(fontSize: 12),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Supprimer',
                onPressed: onDelete,
                icon: const Icon(CupertinoIcons.trash, size: 19),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationsEmpty extends StatelessWidget {
  const _NotificationsEmpty({required this.hasNotifications});

  final bool hasNotifications;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              CupertinoIcons.bell_slash,
              size: 44,
              color: AppColors.forest,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              hasNotifications
                  ? 'Aucune notification dans cette catégorie.'
                  : 'Vous êtes à jour. Les nouvelles importantes apparaîtront ici.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationPreferencesSheet extends ConsumerWidget {
  const _NotificationPreferencesSheet({required this.userId});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preferences = ref.watch(notificationPreferencesProvider(userId));
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Préférences de notifications',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            const Text(
              'Choisissez les informations à recevoir dans l’application.',
            ),
            const SizedBox(height: AppSpacing.sm),
            FilledButton.tonalIcon(
              onPressed: () async {
                try {
                  final granted = await ref
                      .read(localNotificationServiceProvider)
                      .requestPermission();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          granted
                              ? 'Les notifications locales sont autorisées.'
                              : 'Autorisez les notifications dans les réglages de votre appareil.',
                        ),
                      ),
                    );
                  }
                } on PlatformException catch (error) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Les notifications locales sont indisponibles : ${error.message}',
                        ),
                      ),
                    );
                  }
                }
              },
              icon: const Icon(CupertinoIcons.bell),
              label: const Text('Autoriser les notifications locales'),
            ),
            const SizedBox(height: AppSpacing.sm),
            preferences.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(AppSpacing.lg),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (error, stackTrace) =>
                  const Text('Les préférences ne peuvent pas être chargées.'),
              data: (value) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final category in NotificationCategory.values)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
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
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Enregistrement impossible : ${error.message}',
                                ),
                              ),
                            );
                          }
                        }
                      },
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

IconData _iconFor(NotificationCategory category) => switch (category) {
  NotificationCategory.engagement => CupertinoIcons.hand_thumbsup,
  NotificationCategory.campaign => CupertinoIcons.heart,
  NotificationCategory.news => CupertinoIcons.news,
  NotificationCategory.reminder => CupertinoIcons.clock,
};

String _formatDate(DateTime? date) {
  if (date == null) return 'À l’instant';
  return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')} à ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
}
