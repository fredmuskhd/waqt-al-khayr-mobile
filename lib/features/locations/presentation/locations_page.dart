import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../data/location_repository.dart';
import '../domain/location.dart';

class LocationsPage extends ConsumerWidget {
  const LocationsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locations = ref.watch(managedLocationsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lieux solidaires'),
        actions: [
          IconButton(
            tooltip: 'Voir la carte',
            onPressed: () => context.go('/admin/map'),
            icon: const Icon(CupertinoIcons.map),
          ),
          IconButton(
            tooltip: 'Ajouter un lieu',
            onPressed: () => _editLocation(context, ref),
            icon: const Icon(CupertinoIcons.add),
          ),
        ],
      ),
      body: locations.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Les lieux ne peuvent pas être chargés.'),
              TextButton(
                onPressed: () => ref.invalidate(managedLocationsProvider),
                child: const Text('Réessayer'),
              ),
            ],
          ),
        ),
        data: (items) {
          if (items.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(AppSpacing.xl),
                child: Text(
                  'Ajoutez les points de collecte, de distribution et les associations partenaires.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView.separated(
                padding: const EdgeInsets.all(AppSpacing.md),
                itemCount: items.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.sm),
                itemBuilder: (context, index) => _LocationCard(
                  location: items[index],
                  onEdit: () =>
                      _editLocation(context, ref, location: items[index]),
                  onDelete: () => _deleteLocation(context, ref, items[index]),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _editLocation(
    BuildContext context,
    WidgetRef ref, {
    Location? location,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (context) => _LocationEditorDialog(
        location: location,
        onSave: (value) => ref.read(locationRepositoryProvider).save(value),
      ),
    );
  }

  Future<void> _deleteLocation(
    BuildContext context,
    WidgetRef ref,
    Location location,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer ce lieu ?'),
        content: Text(
          '« ${location.name} » ne sera plus visible sur la carte.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await ref.read(locationRepositoryProvider).delete(location.id);
    } on FirebaseException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Suppression impossible : ${error.message}')),
        );
      }
    }
  }
}

class _LocationCard extends StatelessWidget {
  const _LocationCard({
    required this.location,
    required this.onEdit,
    required this.onDelete,
  });

  final Location location;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFFE9F5EF),
                borderRadius: BorderRadius.circular(AppRadii.md),
              ),
              child: Icon(_iconFor(location.type), color: AppColors.forest),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    location.name,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    location.address,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${location.type.label} · ${location.isActive ? 'Actif' : 'Masqué'}',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: location.isActive
                          ? AppColors.forest
                          : AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Modifier',
              onPressed: onEdit,
              icon: const Icon(CupertinoIcons.pencil),
            ),
            IconButton(
              tooltip: 'Supprimer',
              onPressed: onDelete,
              icon: const Icon(CupertinoIcons.trash, color: AppColors.error),
            ),
          ],
        ),
      ),
    );
  }
}

class _LocationEditorDialog extends StatefulWidget {
  const _LocationEditorDialog({required this.onSave, this.location});

  final Location? location;
  final Future<void> Function(Location location) onSave;

  @override
  State<_LocationEditorDialog> createState() => _LocationEditorDialogState();
}

class _LocationEditorDialogState extends State<_LocationEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.location?.name);
  late final _address = TextEditingController(text: widget.location?.address);
  late final _latitude = TextEditingController(
    text: widget.location?.latitude.toString(),
  );
  late final _longitude = TextEditingController(
    text: widget.location?.longitude.toString(),
  );
  late final _description = TextEditingController(
    text: widget.location?.description,
  );
  late final _phone = TextEditingController(text: widget.location?.phoneNumber);
  late final _openingHours = TextEditingController(
    text: widget.location?.openingHours.entries
            .map((entry) => '${entry.key}: ${entry.value}')
            .join('\n') ??
        '',
  );
  late final _campaignIds = TextEditingController(
    text: widget.location?.campaignIds.join(', '),
  );
  late LocationType _type = widget.location?.type ?? LocationType.collection;
  late bool _isActive = widget.location?.isActive ?? true;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _latitude.dispose();
    _longitude.dispose();
    _description.dispose();
    _phone.dispose();
    _openingHours.dispose();
    _campaignIds.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.location == null ? 'Nouveau lieu' : 'Modifier le lieu',
      ),
      content: SizedBox(
        width: 520,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'Nom du lieu'),
                  validator: _required,
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _address,
                  decoration: const InputDecoration(labelText: 'Adresse'),
                  validator: _required,
                ),
                const SizedBox(height: AppSpacing.sm),
                DropdownButtonFormField<LocationType>(
                  initialValue: _type,
                  decoration: const InputDecoration(labelText: 'Type de lieu'),
                  items: [
                    for (final type in LocationType.values)
                      DropdownMenuItem(value: type, child: Text(type.label)),
                  ],
                  onChanged: (type) {
                    if (type != null) setState(() => _type = type);
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _latitude,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Latitude',
                        ),
                        validator: (value) => _coordinate(value, -90, 90),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: TextFormField(
                        controller: _longitude,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Longitude',
                        ),
                        validator: (value) => _coordinate(value, -180, 180),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _description,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Informations utiles (facultatif)',
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Téléphone (facultatif)',
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _openingHours,
                  minLines: 2,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Horaires',
                    hintText: 'Lundi: 09:00–17:00\nMardi: 09:00–17:00',
                    helperText: 'Une ligne par jour (jour : horaires).',
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _campaignIds,
                  decoration: const InputDecoration(
                    labelText:
                        'IDs de campagnes associés (séparés par des virgules)',
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Visible sur la carte'),
                  value: _isActive,
                  onChanged: (value) => setState(() => _isActive = value),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Enregistrer'),
        ),
      ],
    );
  }

  String? _required(String? value) => value == null || value.trim().isEmpty
      ? 'Ce champ est obligatoire.'
      : null;

  String? _coordinate(String? value, double minimum, double maximum) {
    final coordinate = double.tryParse(value?.replaceAll(',', '.') ?? '');
    if (coordinate == null ||
        !coordinate.isFinite ||
        coordinate < minimum ||
        coordinate > maximum) {
      return 'Valeur invalide.';
    }
    return null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final location = Location(
        id: widget.location?.id ?? '',
        name: _name.text.trim(),
        address: _address.text.trim(),
        latitude: double.parse(_latitude.text.replaceAll(',', '.')),
        longitude: double.parse(_longitude.text.replaceAll(',', '.')),
        type: _type,
        description: _description.text.trim(),
        phoneNumber: _phone.text.trim(),
        openingHours: _parseOpeningHours(_openingHours.text),
        isActive: _isActive,
        campaignIds: _campaignIds.text
            .split(',')
            .map((value) => value.trim())
            .where((value) => value.isNotEmpty)
            .toSet()
            .toList(growable: false),
      );
      await widget.onSave(location);
      if (mounted) Navigator.pop(context);
    } on FirebaseException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Enregistrement impossible : ${error.message}'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Map<String, String> _parseOpeningHours(String input) {
    final hours = <String, String>{};
    for (final line in input.split('\n')) {
      final separator = line.indexOf(':');
      if (separator <= 0) continue;
      final day = line.substring(0, separator).trim();
      final value = line.substring(separator + 1).trim();
      if (day.isNotEmpty && value.isNotEmpty) hours[day] = value;
    }
    return hours;
  }
}

IconData _iconFor(LocationType type) => switch (type) {
  LocationType.collection => CupertinoIcons.cube_box_fill,
  LocationType.distribution => CupertinoIcons.heart_fill,
  LocationType.association => CupertinoIcons.building_2_fill,
};
