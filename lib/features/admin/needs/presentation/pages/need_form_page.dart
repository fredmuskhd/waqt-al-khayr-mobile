import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/errors/domain_exception.dart';
import '../../../../../core/utils/formatters.dart';
import '../../../../../core/utils/id_generator.dart';
import '../../../../../core/widgets/confirm_dialog.dart';
import '../../../../../core/widgets/empty_state.dart';
import '../../../../campaigns/presentation/widgets/campaign_visuals.dart';
import '../../../../needs/domain/entities/need.dart';
import '../../../../needs/domain/services/need_validator.dart';
import '../../../../needs/presentation/providers/need_providers.dart';
import '../../../../needs/presentation/widgets/unit_field.dart';

/// Formulaire des besoins : ajout à une campagne ou modification.
///
/// Les quantités reçues / distribuées ne sont pas modifiables ici : elles
/// passent exclusivement par les mouvements de stock.
class NeedFormPage extends ConsumerStatefulWidget {
  const NeedFormPage({super.key, required this.campaignId, this.needId});

  final String campaignId;

  /// null = nouveau besoin.
  final String? needId;

  @override
  ConsumerState<NeedFormPage> createState() => _NeedFormPageState();
}

class _NeedFormPageState extends ConsumerState<NeedFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _target = TextEditingController();
  final _unit = TextEditingController(text: 'unités');
  bool _isUrgent = false;
  Need? _existing;
  bool _loading = false;
  bool _saving = false;

  bool get _isEditing => widget.needId != null;

  @override
  void initState() {
    super.initState();
    _target.addListener(() => setState(() {}));
    if (_isEditing) _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _target.dispose();
    _unit.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final need = await ref.read(needRepositoryProvider).getNeed(widget.needId!);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _existing = need;
      if (need == null) return;
      _name.text = need.name;
      _description.text = need.description ?? '';
      _target.text = Fmt.qty(need.targetQuantity);
      _unit.text = need.unit;
      _isUrgent = need.isUrgent;
    });
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final now = DateTime.now();
    final repo = ref.read(needRepositoryProvider);
    try {
      final need = (_existing ??
              Need(
                id: newId(),
                campaignId: widget.campaignId,
                name: '',
                targetQuantity: 0,
                unit: '',
                createdAt: now,
                updatedAt: now,
              ))
          .copyWith(
        name: _name.text.trim(),
        description: () => _description.text.trim(),
        targetQuantity: NeedValidator.parseQuantity(_target.text),
        unit: _unit.text.trim(),
        isUrgent: _isUrgent,
      );
      if (_isEditing) {
        await repo.updateNeed(need);
      } else {
        await repo.addNeed(need);
      }
      if (!mounted) return;
      showSnack(context, _isEditing ? 'Besoin mis à jour' : 'Besoin ajouté');
      context.pop();
    } on DomainException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final need = _existing!;
    final ok = await showConfirmDialog(
      context,
      title: 'Supprimer « ${need.name} » ?',
      message: 'S\'il possède déjà des mouvements, le besoin sera désactivé '
          'plutôt que supprimé.',
      confirmLabel: 'Supprimer',
      destructive: true,
    );
    if (!ok) return;
    final deleted =
        await ref.read(needRepositoryProvider).deleteOrDeactivate(need.id);
    if (!mounted) return;
    showSnack(context, deleted ? 'Besoin supprimé' : 'Besoin désactivé');
    context.pop();
  }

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
        body: const EmptyState(title: 'Besoin introuvable'),
      );
    }

    final theme = Theme.of(context);
    final existing = _existing;
    final newTarget = NeedValidator.parseQuantity(_target.text);
    final targetBelowReceived = existing != null &&
        newTarget != null &&
        newTarget < existing.receivedQuantity;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Modifier le besoin' : 'Nouveau besoin'),
        actions: [
          if (_isEditing)
            IconButton(
              tooltip: 'Supprimer',
              onPressed: _delete,
              icon: const Icon(CupertinoIcons.trash),
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              validator: NeedValidator.name,
              decoration: const InputDecoration(
                labelText: 'Nom du besoin *',
                hintText: 'Ex. Pain, Huile alimentaire, Couvertures',
              ),
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _target,
                    validator: NeedValidator.target,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Quantité cible *',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: UnitField(
                    controller: _unit,
                    validator: NeedValidator.unit,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _description,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Description (facultative)',
                hintText: 'Ex. pain complet de préférence',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _isUrgent,
              onChanged: (v) => setState(() => _isUrgent = v),
              secondary: Icon(
                CupertinoIcons.flame,
                color: _isUrgent ? CampaignColors.urgent : null,
              ),
              title: const Text('Besoin urgent'),
              subtitle: const Text(
                'Affiché en alerte sur la page de la campagne',
              ),
            ),
            if (existing != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: CampaignColors.ivory,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  'Déjà reçu : ${Fmt.qty(existing.receivedQuantity)} '
                  '${existing.unit} · distribué : '
                  '${Fmt.qty(existing.distributedQuantity)} ${existing.unit}\n'
                  'Ces quantités se modifient depuis le suivi des collectes '
                  '(réception, distribution, correction).',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ],
            if (targetBelowReceived) ...[
              const SizedBox(height: 8),
              Text(
                'Attention : l\'objectif est inférieur à la quantité déjà '
                'reçue. Le besoin apparaîtra comme atteint.',
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
              icon: const Icon(CupertinoIcons.checkmark_alt),
              label: Text(_isEditing ? 'Enregistrer' : 'Ajouter le besoin'),
            ),
          ],
        ),
      ),
    );
  }
}
