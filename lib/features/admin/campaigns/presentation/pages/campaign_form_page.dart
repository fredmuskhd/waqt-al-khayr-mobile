import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../../core/errors/domain_exception.dart';
import '../../../../../core/session/current_user_provider.dart';
import '../../../../../core/utils/formatters.dart';
import '../../../../../core/utils/id_generator.dart';
import '../../../../../core/widgets/confirm_dialog.dart';
import '../../../../../core/widgets/empty_state.dart';
import '../../../../campaigns/campaign_paths.dart';
import 'location_picker_page.dart';
import '../../../../campaigns/domain/entities/campaign.dart';
import '../../../../campaigns/domain/entities/campaign_category.dart';
import '../../../../campaigns/domain/entities/campaign_overview.dart';
import '../../../../campaigns/domain/services/campaign_validator.dart';
import '../../../../campaigns/presentation/providers/campaign_providers.dart';
import '../../../../campaigns/presentation/widgets/campaign_visuals.dart';
import '../../../../needs/domain/entities/need.dart';
import '../../../../needs/domain/services/need_validator.dart';
import '../../../../needs/presentation/providers/need_providers.dart';
import '../../../../needs/presentation/widgets/unit_field.dart';

/// Page 16 — Création / modification d'une campagne, en 5 étapes :
/// informations, période, localisation, besoins, publication.
class CampaignFormPage extends ConsumerStatefulWidget {
  const CampaignFormPage({super.key, this.campaignId});

  /// null = création.
  final String? campaignId;

  @override
  ConsumerState<CampaignFormPage> createState() => _CampaignFormPageState();
}

class _CampaignFormPageState extends ConsumerState<CampaignFormPage> {
  static const _stepFields = [
    {CampaignField.title, CampaignField.description, CampaignField.category},
    {CampaignField.startDate, CampaignField.endDate},
    {CampaignField.location, CampaignField.coordinates},
    {CampaignField.needs},
    <String>{},
  ];

  final _title = TextEditingController();
  final _description = TextEditingController();
  final _locationName = TextEditingController();
  final _address = TextEditingController();
  final _latitude = TextEditingController();
  final _longitude = TextEditingController();
  final _customCategoryName = TextEditingController();

  late final String _campaignId = widget.campaignId ?? newId();
  Campaign? _existing;
  String? _categoryId;
  String get _customCategoryId => 'custom-$_campaignId';
  List<String> _extraCategoryIds = [];
  String? _coverImage;
  DateTime? _start;
  DateTime? _end;
  final List<_NeedDraft> _needs = [];

  int _step = 0;
  bool _loading = false;
  bool _saving = false;

  /// Après une première tentative, les erreurs s'actualisent en direct.
  PublicationMode? _attemptedMode;

  bool get _isEditing => widget.campaignId != null;

  /// Une campagne déjà publiée garde son statut : on enregistre seulement
  /// les modifications (le statut se change depuis le menu d'actions).
  bool get _keepStatus {
    final s = _existing?.status;
    return s != null &&
        s != CampaignStatus.draft &&
        s != CampaignStatus.scheduled;
  }

  // ---------------------------------------------------------------------------
  // Cycle de vie
  // ---------------------------------------------------------------------------

  @override
  void initState() {
    super.initState();
    for (final c in [
      _title,
      _description,
      _locationName,
      _address,
      _latitude,
      _longitude,
      _customCategoryName,
    ]) {
      c.addListener(_onFieldChanged);
    }
    if (_isEditing) _load();
  }

  @override
  void dispose() {
    for (final c in [
      _title,
      _description,
      _locationName,
      _address,
      _latitude,
      _longitude,
      _customCategoryName,
    ]) {
      c.dispose();
    }
    for (final n in _needs) {
      n.dispose();
    }
    super.dispose();
  }

  void _onFieldChanged() {
    if (_attemptedMode != null && mounted) setState(() {});
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final campaign =
        await ref.read(campaignRepositoryProvider).getCampaign(_campaignId);
    final needs = await ref
        .read(needRepositoryProvider)
        .watchNeeds(_campaignId, includeInactive: true)
        .first;
    if (!mounted) return;
    setState(() {
      _loading = false;
      _existing = campaign;
      if (campaign == null) return;
      _title.text = campaign.title;
      _description.text = campaign.description;
      _locationName.text = campaign.locationName ?? '';
      _address.text = campaign.address ?? '';
      _latitude.text = campaign.latitude?.toString() ?? '';
      _longitude.text = campaign.longitude?.toString() ?? '';
      _categoryId = campaign.categoryId;
      _customCategoryName.text = campaign.customCategoryName ?? '';
      _extraCategoryIds = List.of(campaign.additionalCategoryIds);
      _coverImage = campaign.coverImage;
      _start = campaign.startDate;
      _end = campaign.endDate;
      _needs.addAll(needs.map((n) => _NeedDraft.fromNeed(n, _onFieldChanged)));
    });
  }

  // ---------------------------------------------------------------------------
  // Construction des objets métier à partir du formulaire
  // ---------------------------------------------------------------------------

  Campaign _buildCampaign() {
    final now = DateTime.now();
    return Campaign(
      id: _campaignId,
      title: _title.text.trim(),
      description: _description.text.trim(),
      coverImage: _coverImage,
      categoryId: _categoryId,
      customCategoryName: _categoryId == _customCategoryId
          ? _customCategoryName.text.trim()
          : null,
      additionalCategoryIds: _extraCategoryIds,
      organizerId: _existing?.organizerId ?? ref.read(currentUserProvider).id,
      startDate: _start,
      endDate: _end,
      status: _existing?.status ?? CampaignStatus.draft,
      locationName: _locationName.text.trim(),
      address: _address.text.trim(),
      latitude: NeedValidator.parseQuantity(_latitude.text),
      longitude: NeedValidator.parseQuantity(_longitude.text),
      createdAt: _existing?.createdAt ?? now,
      updatedAt: now,
    );
  }

  List<Need> _buildNeeds() {
    final now = DateTime.now();
    return [for (final d in _needs) d.toNeed(_campaignId, now)];
  }

  PublicationMode _validationModeFor(PublicationMode requested) {
    if (!_keepStatus) return requested;
    // En cours / suspendue : la campagne est publique → règles complètes.
    // Terminée / annulée / archivée : corrections mineures → règles minimales.
    return _existing!.status.isFinished
        ? PublicationMode.draft
        : PublicationMode.publishNow;
  }

  Map<String, String> _computeErrors(PublicationMode mode) {
    final errors = CampaignValidator.validate(
      _buildCampaign(),
      _buildNeeds(),
      _validationModeFor(mode),
      DateTime.now(),
    );
    final latText = _latitude.text.trim();
    final lngText = _longitude.text.trim();
    if (_categoryId == _customCategoryId) {
      final name = _customCategoryName.text.trim();
      if (name.length < 2) {
        errors[CampaignField.category] =
            'Saisissez un nom de catégorie (2 caractères minimum).';
      } else if (name.length > 50) {
        errors[CampaignField.category] =
            'Le nom de la catégorie ne peut pas dépasser 50 caractères.';
      }
    }
    if ((latText.isNotEmpty &&
            NeedValidator.parseQuantity(latText) == null) ||
        (lngText.isNotEmpty &&
            NeedValidator.parseQuantity(lngText) == null)) {
      errors[CampaignField.coordinates] = 'Coordonnées invalides.';
    }
    return errors;
  }

  Map<String, String> get _errors => _attemptedMode == null
      ? const {}
      : _computeErrors(_attemptedMode!);

  // ---------------------------------------------------------------------------
  // Actions
  // ---------------------------------------------------------------------------

  Future<void> _save(PublicationMode mode) async {
    final errors = _computeErrors(mode);
    setState(() => _attemptedMode = mode);
    if (errors.isNotEmpty) {
      final firstStep = _stepFields.indexWhere(
        (fields) => fields.any(errors.containsKey),
      );
      setState(() => _step = firstStep < 0 ? _step : firstStep);
      showSnack(context, 'Corrigez les champs signalés.', error: true);
      return;
    }

    final status = _keepStatus ? _existing!.status : mode.targetStatus;
    setState(() => _saving = true);
    try {
      await ref.read(campaignRepositoryProvider).saveCampaign(
            _buildCampaign().copyWith(status: status),
            _buildNeeds(),
          );
      if (!mounted) return;
      showSnack(context, switch (status) {
        CampaignStatus.draft => 'Brouillon enregistré',
        CampaignStatus.scheduled =>
          'Campagne programmée pour le ${Fmt.dateTime(_start)}',
        CampaignStatus.active when !_keepStatus => 'Campagne publiée 🎉',
        _ => 'Modifications enregistrées',
      });
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(CampaignPaths.admin);
      }
    } on DomainException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } catch (e) {
      if (mounted) showSnack(context, 'Enregistrement impossible : $e', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _openPreview(List<CampaignCategory> categories) {
    final campaign = _buildCampaign();
    final previewStatus = _keepStatus
        ? campaign.status
        : (_start != null && _start!.isAfter(DateTime.now())
            ? CampaignStatus.scheduled
            : CampaignStatus.active);
    final overview = CampaignOverview(
      campaign: campaign.copyWith(
        status: previewStatus,
        title: campaign.title.isEmpty ? 'Titre de la campagne' : null,
      ),
      category: categories.where((c) => c.id == _categoryId).firstOrNull ??
          (_categoryId == _customCategoryId &&
                  _customCategoryName.text.trim().isNotEmpty
              ? CampaignCategory(
                  id: _customCategoryId,
                  name: _customCategoryName.text.trim(),
                  iconName: 'heart',
                )
              : null),
      needs: _buildNeeds().where((n) => n.isActive && n.name.isNotEmpty).toList(),
    );
    context.push(CampaignPaths.preview, extra: overview);
  }

  Future<void> _pickCover() async {
    final current = _coverImage;
    final controller = TextEditingController(
      text: current != null && current.startsWith('https://') ? current : '',
    );
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Image de couverture'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(100, 46)),
              onPressed: () => Navigator.pop(ctx, '__gallery__'),
              icon: const Icon(CupertinoIcons.photo),
              label: const Text('Choisir dans la galerie'),
            ),
            const SizedBox(height: 16),
            const Text('ou coller un lien'),
            const SizedBox(height: 8),
            TextField(
              controller: controller,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'Lien de l\'image (https://...)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(100, 46)),
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Valider'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result == null || !mounted) return;
    if (result == '__gallery__') {
      await _pickFromGallery();
      return;
    }
    if (result.isEmpty) {
      setState(() => _coverImage = null);
      return;
    }
    if (!result.startsWith('https://')) {
      showSnack(context, 'Le lien doit commencer par https://', error: true);
      return;
    }
    setState(() => _coverImage = result);
  }

  Future<void> _pickFromGallery() async {
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 900,
        maxHeight: 900,
        imageQuality: 60,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.length > 300 * 1024) {
        if (mounted) {
          showSnack(
            context,
            'Image trop lourde (max 300 Ko). Choisissez-en une plus petite.',
            error: true,
          );
        }
        return;
      }
      final mime =
          file.name.toLowerCase().endsWith('.png') ? 'image/png' : 'image/jpeg';
      if (mounted) {
        setState(() => _coverImage = 'data:$mime;base64,${base64Encode(bytes)}');
      }
    } catch (e) {
      if (mounted) {
        showSnack(context, 'Impossible de charger l\'image : $e', error: true);
      }
    }
  }
  Future<DateTime?> _pickDateTime(DateTime? initial, TimeOfDay defaultTime) async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: initial ?? now,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 5),
      helpText: 'Choisir une date',
      cancelText: 'Annuler',
      confirmText: 'Valider',
    );
    if (date == null || !mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime:
          initial != null ? TimeOfDay.fromDateTime(initial) : defaultTime,
      helpText: 'Choisir une heure',
      cancelText: 'Annuler',
      confirmText: 'Valider',
    );
    final t = time ?? defaultTime;
    return DateTime(date.year, date.month, date.day, t.hour, t.minute);
  }

  void _toggleCategory(String id) {
    setState(() {
      final all = [
        ?_categoryId,
        ..._extraCategoryIds,
      ];
      if (all.contains(id)) {
        all.remove(id);
      } else {
        all.add(id);
      }
      _categoryId = all.isEmpty ? null : all.first;
      _extraCategoryIds = all.length > 1 ? all.sublist(1) : [];
    });
  }

  void _toggleCustomCategory() {
    setState(() {
      final selected = [?_categoryId, ..._extraCategoryIds];
      if (selected.contains(_customCategoryId)) {
        selected.remove(_customCategoryId);
        _categoryId = selected.isEmpty ? null : selected.first;
        _extraCategoryIds = selected.length > 1 ? selected.sublist(1) : [];
      } else {
        selected.removeWhere((id) => id == _customCategoryId);
        _categoryId = _customCategoryId;
        _extraCategoryIds = selected;
      }
    });
  }

  void _addNeed() {
    setState(() => _needs.add(_NeedDraft(onChanged: _onFieldChanged)));
  }

  Future<void> _removeNeed(_NeedDraft draft) async {
    if (draft.received > 0) {
      final ok = await showConfirmDialog(
        context,
        title: 'Retirer « ${draft.name.text} » ?',
        message: 'Ce besoin a déjà des réceptions enregistrées : il sera '
            'désactivé (et non supprimé) afin de conserver l\'historique.',
        confirmLabel: 'Désactiver',
      );
      if (!ok || !mounted) return;
      setState(() => draft.isActive = false);
      return;
    }
    setState(() {
      _needs.remove(draft);
      draft.dispose();
    });
  }

  // ---------------------------------------------------------------------------
  // Interface
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (_isEditing && _existing == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyState(
          icon: CupertinoIcons.exclamationmark_circle,
          title: 'Campagne introuvable',
        ),
      );
    }

    final categories = ref.watch(categoriesProvider).value ?? const [];
    final errors = _errors;

    StepState stateOf(int i) {
      if (_stepFields[i].any(errors.containsKey)) return StepState.error;
      if (i < _step) return StepState.complete;
      return StepState.indexed;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Modifier la campagne' : 'Nouvelle campagne'),
        actions: [
          IconButton(
            tooltip: 'Aperçu',
            onPressed: () => _openPreview(categories),
            icon: const Icon(CupertinoIcons.eye),
          ),
        ],
      ),
      body: AbsorbPointer(
        absorbing: _saving,
        child: Stepper(
          currentStep: _step,
          onStepTapped: (i) => setState(() => _step = i),
          onStepContinue: _step < 4 ? () => setState(() => _step++) : null,
          onStepCancel: _step > 0 ? () => setState(() => _step--) : null,
          controlsBuilder: (context, details) {
            if (details.stepIndex == 4) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Row(
                children: [
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(100, 46),
                    ),
                    onPressed: details.onStepContinue,
                    child: const Text('Suivant'),
                  ),
                  const SizedBox(width: 8),
                  if (details.stepIndex > 0)
                    TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(80, 46),
                      ),
                      onPressed: details.onStepCancel,
                      child: const Text('Retour'),
                    ),
                ],
              ),
            );
          },
          steps: [
            Step(
              title: const Text('Informations générales'),
              subtitle: const Text('Titre, description, catégorie, image'),
              state: stateOf(0),
              isActive: _step >= 0,
              content: _InfoStep(
                title: _title,
                description: _description,
                categories: categories,
                selectedIds: [
                  ?_categoryId,
                  ..._extraCategoryIds,
                ],
                onToggleCategory: _toggleCategory,
                customCategoryName: _customCategoryName,
                customCategorySelected:
                    _categoryId == _customCategoryId ||
                    _extraCategoryIds.contains(_customCategoryId),
                onToggleCustomCategory: _toggleCustomCategory,
                coverImage: _coverImage,
                onPickCover: _pickCover,
                onRemoveCover: () => setState(() => _coverImage = null),
                errors: errors,
              ),
            ),
            Step(
              title: const Text('Période'),
              subtitle: Text(Fmt.period(_start, _end)),
              state: stateOf(1),
              isActive: _step >= 1,
              content: Column(
                children: [
                  _DateTile(
                    label: 'Date et heure de début',
                    value: _start,
                    error: errors[CampaignField.startDate],
                    onTap: () async {
                      final d = await _pickDateTime(
                        _start,
                        const TimeOfDay(hour: 8, minute: 0),
                      );
                      if (d != null && mounted) setState(() => _start = d);
                    },
                  ),
                  const SizedBox(height: 10),
                  _DateTile(
                    label: 'Date et heure de fin',
                    value: _end,
                    error: errors[CampaignField.endDate],
                    onTap: () async {
                      final d = await _pickDateTime(
                        _end ?? _start?.add(const Duration(days: 30)),
                        const TimeOfDay(hour: 20, minute: 0),
                      );
                      if (d != null && mounted) setState(() => _end = d);
                    },
                  ),
                ],
              ),
            ),
            Step(
              title: const Text('Localisation'),
              subtitle: const Text('Lieu principal de collecte'),
              state: stateOf(2),
              isActive: _step >= 2,
              content: _LocationStep(
                name: _locationName,
                address: _address,
                latitude: _latitude,
                longitude: _longitude,
                errors: errors,
              ),
            ),
            Step(
              title: const Text('Besoins'),
              subtitle: Text(
                '${_needs.where((n) => n.isActive).length} besoin(s)',
              ),
              state: stateOf(3),
              isActive: _step >= 3,
              content: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final draft in _needs)
                    _NeedDraftCard(
                      key: ValueKey(draft.localId),
                      draft: draft,
                      showErrors: _attemptedMode != null,
                      onRemove: () => _removeNeed(draft),
                      onChanged: () => setState(() {}),
                    ),
                  if (errors[CampaignField.needs] != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        errors[CampaignField.needs]!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  OutlinedButton.icon(
                    onPressed: _addNeed,
                    icon: const Icon(CupertinoIcons.add),
                    label: const Text('Ajouter un besoin'),
                  ),
                ],
              ),
            ),
            Step(
              title: const Text('Publication'),
              subtitle: Text(
                _keepStatus
                    ? 'Statut actuel : ${_existing!.status.label}'
                    : 'Aperçu, brouillon, programmation',
              ),
              state: stateOf(4),
              isActive: _step >= 4,
              content: _PublishStep(
                errors: errors,
                keepStatus: _keepStatus,
                saving: _saving,
                start: _start,
                onPreview: () => _openPreview(categories),
                onSave: _save,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// Brouillon de besoin (état local du formulaire)
// =============================================================================

class _NeedDraft {
  _NeedDraft({
    required VoidCallback onChanged,
    this.id,
    String name = '',
    String? description,
    double? target,
    String unit = 'unités',
    this.isUrgent = false,
    this.isActive = true,
    this.received = 0,
    this.distributed = 0,
    this.createdAt,
  })  : localId = id ?? newId(),
        name = TextEditingController(text: name),
        description = TextEditingController(text: description ?? ''),
        target = TextEditingController(text: target == null ? '' : Fmt.qty(target)),
        unit = TextEditingController(text: unit) {
    for (final c in [this.name, this.description, this.target, this.unit]) {
      c.addListener(onChanged);
    }
  }

  factory _NeedDraft.fromNeed(Need n, VoidCallback onChanged) => _NeedDraft(
        onChanged: onChanged,
        id: n.id,
        name: n.name,
        description: n.description,
        target: n.targetQuantity,
        unit: n.unit,
        isUrgent: n.isUrgent,
        isActive: n.isActive,
        received: n.receivedQuantity,
        distributed: n.distributedQuantity,
        createdAt: n.createdAt,
      );

  /// Identifiant en base (null = nouveau besoin).
  final String? id;

  /// Identifiant stable pour les clés de widgets et l'insertion.
  final String localId;
  final TextEditingController name;
  final TextEditingController description;
  final TextEditingController target;
  final TextEditingController unit;
  bool isUrgent;
  bool isActive;
  final double received;
  final double distributed;
  final DateTime? createdAt;

  Need toNeed(String campaignId, DateTime now) => Need(
        id: localId,
        campaignId: campaignId,
        name: name.text.trim(),
        description: description.text.trim(),
        targetQuantity: NeedValidator.parseQuantity(target.text) ?? 0,
        unit: unit.text.trim(),
        isUrgent: isUrgent,
        isActive: isActive,
        receivedQuantity: received,
        distributedQuantity: distributed,
        createdAt: createdAt ?? now,
        updatedAt: now,
      );

  void dispose() {
    name.dispose();
    description.dispose();
    target.dispose();
    unit.dispose();
  }
}

// =============================================================================
// Étapes
// =============================================================================

class _InfoStep extends StatelessWidget {
  const _InfoStep({
    required this.title,
    required this.description,
    required this.categories,
    required this.selectedIds,
    required this.onToggleCategory,
    required this.customCategoryName,
    required this.customCategorySelected,
    required this.onToggleCustomCategory,
    required this.coverImage,
    required this.onPickCover,
    required this.onRemoveCover,
    required this.errors,
  });

  final TextEditingController title;
  final TextEditingController description;
  final List<CampaignCategory> categories;
  final List<String> selectedIds;
  final ValueChanged<String> onToggleCategory;
  final TextEditingController customCategoryName;
  final bool customCategorySelected;
  final VoidCallback onToggleCustomCategory;
  final String? coverImage;
  final VoidCallback onPickCover;
  final VoidCallback onRemoveCover;
  final Map<String, String> errors;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selectedCategory =
        categories
            .where((c) => c.id == (selectedIds.isEmpty ? null : selectedIds.first))
            .firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: title,
          maxLength: 120,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: 'Titre *',
            hintText: 'Ex. Un Ramadan pour tous',
            errorText: errors[CampaignField.title],
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: description,
          minLines: 3,
          maxLines: 6,
          maxLength: 2000,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: 'Description *',
            hintText: 'Objectif, bénéficiaires, déroulement…',
            alignLabelWithHint: true,
            errorText: errors[CampaignField.description],
          ),
        ),
        const SizedBox(height: 12),
        Text('Catégories * (une ou plusieurs)', style: theme.textTheme.labelLarge),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final cat in categories)
              ChoiceChip(
                avatar: Icon(CategoryIcons.of(cat.iconName), size: 16),
                label: Text(cat.name),
                selected: selectedIds.contains(cat.id),
                onSelected: (_) => onToggleCategory(cat.id),
              ),
            ChoiceChip(
              avatar: const Icon(CupertinoIcons.add, size: 16),
              label: const Text('Autre'),
              selected: customCategorySelected,
              onSelected: (_) => onToggleCustomCategory(),
            ),
          ],
        ),
        if (customCategorySelected) ...[
          const SizedBox(height: 8),
          TextField(
            controller: customCategoryName,
            maxLength: 50,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: 'Nom de la catégorie *',
              hintText: 'Ex. Soutien scolaire',
              errorText: errors[CampaignField.category],
            ),
          ),
        ],
        if (!customCategorySelected &&
            errors[CampaignField.category] != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              errors[CampaignField.category]!,
              style: TextStyle(color: theme.colorScheme.error, fontSize: 12),
            ),
          ),
        const SizedBox(height: 16),
        Text('Image de couverture', style: theme.textTheme.labelLarge),
        const SizedBox(height: 8),
        Stack(
          children: [
            CampaignCover(
              imagePath: coverImage,
              iconName: selectedCategory?.iconName,
              height: 150,
              borderRadius: BorderRadius.circular(14),
            ),
            Positioned(
              right: 8,
              bottom: 8,
              child: Row(
                children: [
                  if (coverImage != null)
                    IconButton.filledTonal(
                      tooltip: 'Retirer l\'image',
                      onPressed: onRemoveCover,
                      icon: const Icon(CupertinoIcons.trash),
                    ),
                  const SizedBox(width: 6),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(110, 40),
                    ),
                    onPressed: onPickCover,
                    icon: const Icon(CupertinoIcons.photo),
                    label: Text(coverImage == null ? 'Choisir' : 'Changer'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _DateTile extends StatelessWidget {
  const _DateTile({
    required this.label,
    required this.value,
    required this.onTap,
    this.error,
  });

  final String label;
  final DateTime? value;
  final VoidCallback onTap;
  final String? error;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: '$label *',
          errorText: error,
          suffixIcon: const Icon(CupertinoIcons.calendar),
        ),
        child: Text(value == null ? 'Choisir…' : Fmt.dateTime(value)),
      ),
    );
  }
}

class _LocationStep extends StatefulWidget {
  const _LocationStep({
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.errors,
  });

  final TextEditingController name;
  final TextEditingController address;
  final TextEditingController latitude;
  final TextEditingController longitude;
  final Map<String, String> errors;

  @override
  State<_LocationStep> createState() => _LocationStepState();
}

class _LocationStepState extends State<_LocationStep> {
  bool _locating = false;

  Future<void> _useCurrentPosition() async {
    setState(() => _locating = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _showLocationMessage('Activez la localisation de votre appareil.');
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _showLocationMessage(
          permission == LocationPermission.deniedForever
              ? 'Autorisez la localisation dans les réglages de l’application.'
              : 'L’accès à votre position a été refusé.',
        );
        return;
      }
      final position = await Geolocator.getCurrentPosition();
      if (!mounted) return;
      widget.latitude.text = position.latitude.toStringAsFixed(6);
      widget.longitude.text = position.longitude.toStringAsFixed(6);
    } on LocationServiceDisabledException {
      _showLocationMessage('Activez la localisation de votre appareil.');
    } on PermissionDeniedException {
      _showLocationMessage('L’accès à votre position a été refusé.');
    } on PlatformException catch (error) {
      _showLocationMessage(
        'Position indisponible : ${error.message ?? error.code}',
      );
    } catch (error) {
      _showLocationMessage('Impossible de récupérer votre position : $error');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _showLocationMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.name;
    final address = widget.address;
    final latitude = widget.latitude;
    final longitude = widget.longitude;
    final errors = widget.errors;
    const numberKeyboard =
        TextInputType.numberWithOptions(decimal: true, signed: true);
    final numberFilter = [
      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\-]')),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: name,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: 'Lieu principal *',
            hintText: 'Ex. Centre de collecte Al Amal',
            errorText: errors[CampaignField.location],
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: address,
          decoration: const InputDecoration(labelText: 'Adresse'),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: latitude,
                keyboardType: numberKeyboard,
                inputFormatters: numberFilter,
                decoration: const InputDecoration(labelText: 'Latitude'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: longitude,
                keyboardType: numberKeyboard,
                inputFormatters: numberFilter,
                decoration: const InputDecoration(labelText: 'Longitude'),
              ),
            ),
          ],
        ),
        if (errors[CampaignField.coordinates] != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              errors[CampaignField.coordinates]!,
              style: TextStyle(
                color: Theme.of(context).colorScheme.error,
                fontSize: 12,
              ),
            ),
          ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _locating ? null : _useCurrentPosition,
            icon: _locating
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(CupertinoIcons.location_fill),
            label: Text(
              _locating ? 'Localisation…' : 'Utiliser ma position actuelle',
            ),
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () async {
              final result = await Navigator.of(context).push<List<double>>(
                MaterialPageRoute(
                  builder: (_) => LocationPickerPage(
                    initialLatitude: NeedValidator.parseQuantity(latitude.text),
                    initialLongitude:
                        NeedValidator.parseQuantity(longitude.text),
                  ),
                ),
              );
              if (result != null) {
                latitude.text = result[0].toStringAsFixed(6);
                longitude.text = result[1].toStringAsFixed(6);
              }
            },
            icon: const Icon(CupertinoIcons.map),
            label: const Text('Choisir sur la carte'),
          ),
        ),
        Text(
          'Les coordonnées servent au tri par proximité et à la carte.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _NeedDraftCard extends StatelessWidget {
  const _NeedDraftCard({
    super.key,
    required this.draft,
    required this.showErrors,
    required this.onRemove,
    required this.onChanged,
  });

  final _NeedDraft draft;
  final bool showErrors;
  final VoidCallback onRemove;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    if (!draft.isActive) {
      return Card(
        elevation: 0,
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
        child: ListTile(
          leading: const Icon(CupertinoIcons.eye_slash),
          title: Text(draft.name.text),
          subtitle: const Text('Besoin désactivé (historique conservé)'),
          trailing: TextButton(
            onPressed: () {
              draft.isActive = true;
              onChanged();
            },
            child: const Text('Réactiver'),
          ),
        ),
      );
    }

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 6, 12),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: draft.name,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: 'Nom du besoin *',
                      hintText: 'Ex. Pain, Huile, Couvertures',
                      errorText:
                          showErrors ? NeedValidator.name(draft.name.text) : null,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Retirer ce besoin',
                  onPressed: onRemove,
                  icon: Icon(CupertinoIcons.trash, color: scheme.error),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextField(
                      controller: draft.target,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                      ],
                      decoration: InputDecoration(
                        labelText: 'Quantité cible *',
                        errorText: showErrors
                            ? NeedValidator.target(draft.target.text)
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: UnitField(
                      controller: draft.unit,
                      errorText:
                          showErrors ? NeedValidator.unit(draft.unit.text) : null,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextField(
                controller: draft.description,
                decoration: const InputDecoration(
                  labelText: 'Description (facultative)',
                ),
              ),
            ),
            SwitchListTile(
              contentPadding: const EdgeInsets.only(right: 8),
              value: draft.isUrgent,
              onChanged: (v) {
                draft.isUrgent = v;
                onChanged();
              },
              title: const Text('Besoin urgent'),
              subtitle: const Text('Mis en avant auprès des donateurs'),
              secondary: Icon(
                CupertinoIcons.flame,
                color: draft.isUrgent ? CampaignColors.urgent : null,
              ),
            ),
            if (draft.received > 0)
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Déjà reçu : ${Fmt.qty(draft.received)} · distribué : '
                  '${Fmt.qty(draft.distributed)} (modifiable uniquement via '
                  'les mouvements de stock)',
                  style: theme.textTheme.bodySmall,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PublishStep extends StatelessWidget {
  const _PublishStep({
    required this.errors,
    required this.keepStatus,
    required this.saving,
    required this.start,
    required this.onPreview,
    required this.onSave,
  });

  final Map<String, String> errors;
  final bool keepStatus;
  final bool saving;
  final DateTime? start;
  final VoidCallback onPreview;
  final ValueChanged<PublicationMode> onSave;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (errors.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: scheme.errorContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Informations manquantes',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: scheme.onErrorContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                for (final message in errors.values.toSet())
                  Text(
                    '• $message',
                    style: TextStyle(color: scheme.onErrorContainer),
                  ),
              ],
            ),
          ),
        OutlinedButton.icon(
          onPressed: onPreview,
          icon: const Icon(CupertinoIcons.eye),
          label: const Text('Aperçu avant publication'),
        ),
        const SizedBox(height: 16),
        if (saving)
          const Center(child: CircularProgressIndicator())
        else if (keepStatus)
          FilledButton.icon(
            onPressed: () => onSave(PublicationMode.publishNow),
            icon: const Icon(CupertinoIcons.checkmark_circle),
            label: const Text('Enregistrer les modifications'),
          )
        else ...[
          FilledButton.icon(
            onPressed: () => onSave(PublicationMode.publishNow),
            icon: const Icon(CupertinoIcons.paperplane),
            label: Text(PublicationMode.publishNow.label),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => onSave(PublicationMode.schedule),
            icon: const Icon(CupertinoIcons.calendar_badge_plus),
            label: Text(
              start != null && start!.isAfter(DateTime.now())
                  ? 'Programmer pour le ${Fmt.date(start)}'
                  : PublicationMode.schedule.label,
            ),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () => onSave(PublicationMode.draft),
            icon: const Icon(CupertinoIcons.doc_text),
            label: Text(PublicationMode.draft.label),
          ),
          const SizedBox(height: 6),
          Text(
            'Un brouillon n\'exige qu\'un titre. Une campagne programmée est '
            'publiée automatiquement à sa date de début.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ],
    );
  }
}
