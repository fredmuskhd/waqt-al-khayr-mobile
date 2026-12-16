import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../data/beneficiary_repository.dart';
import '../domain/beneficiary.dart';

class BeneficiariesPage extends ConsumerWidget {
  const BeneficiariesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final beneficiaries = ref.watch(beneficiariesProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bénéficiaires'),
        actions: [
          IconButton(
            tooltip: 'Ajouter un bénéficiaire',
            onPressed: () => _edit(context, ref),
            icon: const Icon(CupertinoIcons.person_add),
          ),
        ],
      ),
      body: beneficiaries.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Impossible de charger les bénéficiaires : $error'),
                TextButton(
                  onPressed: () => ref.invalidate(beneficiariesProvider),
                  child: const Text('Réessayer'),
                ),
              ],
            ),
          ),
        ),
        data: (items) => items.isEmpty
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.lg),
                  child: Text(
                    'Aucun bénéficiaire enregistré. Ajoutez une personne ou une famille pour suivre les aides distribuées.',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : ListView.separated(
                padding: const EdgeInsets.all(AppSpacing.md),
                itemCount: items.length,
                separatorBuilder: (context, index) =>
                    const SizedBox(height: AppSpacing.xs),
                itemBuilder: (context, index) {
                  final beneficiary = items[index];
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: const Color(0xFFE9F5EF),
                        child: Icon(
                          beneficiary.kind == BeneficiaryKind.family
                              ? CupertinoIcons.person_2_fill
                              : CupertinoIcons.person_fill,
                          color: AppColors.forest,
                        ),
                      ),
                      title: Text(beneficiary.name),
                      subtitle: Text(
                        '${beneficiary.kind.label} · '
                        '${beneficiary.householdSize} '
                        '${beneficiary.householdSize == 1 ? 'personne' : 'personnes'}'
                        '${beneficiary.isActive ? '' : ' · Archivé'}',
                      ),
                      onTap: () => _edit(context, ref, beneficiary),
                      trailing: Switch.adaptive(
                        value: beneficiary.isActive,
                        onChanged: (active) =>
                            _setActive(context, ref, beneficiary, active),
                      ),
                    ),
                  );
                },
              ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context, ref),
        icon: const Icon(CupertinoIcons.add),
        label: const Text('Ajouter'),
      ),
    );
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref, [
    Beneficiary? initial,
  ]) async {
    final beneficiary = await showDialog<Beneficiary>(
      context: context,
      builder: (context) => _BeneficiaryEditor(initial: initial),
    );
    if (beneficiary == null) return;
    try {
      await ref.read(beneficiaryRepositoryProvider).save(beneficiary);
    } on FirebaseException catch (error) {
      if (context.mounted) {
        _showMessage(context, 'Enregistrement impossible : ${error.message}');
      }
    } on StateError catch (error) {
      if (context.mounted) _showMessage(context, '$error');
    } on ArgumentError catch (error) {
      if (context.mounted) _showMessage(context, '$error');
    }
  }

  Future<void> _setActive(
    BuildContext context,
    WidgetRef ref,
    Beneficiary beneficiary,
    bool active,
  ) async {
    try {
      await ref
          .read(beneficiaryRepositoryProvider)
          .setActive(beneficiary.id, active: active);
    } on FirebaseException catch (error) {
      if (context.mounted) {
        _showMessage(context, 'Mise à jour impossible : ${error.message}');
      }
    } on StateError catch (error) {
      if (context.mounted) _showMessage(context, '$error');
    }
  }

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}

class _BeneficiaryEditor extends StatefulWidget {
  const _BeneficiaryEditor({this.initial});

  final Beneficiary? initial;

  @override
  State<_BeneficiaryEditor> createState() => _BeneficiaryEditorState();
}

class _BeneficiaryEditorState extends State<_BeneficiaryEditor> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.initial?.name);
  late final _householdSize = TextEditingController(
    text: '${widget.initial?.householdSize ?? 1}',
  );
  late BeneficiaryKind _kind = widget.initial?.kind ?? BeneficiaryKind.person;

  @override
  void dispose() {
    _name.dispose();
    _householdSize.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isFamily = _kind == BeneficiaryKind.family;
    return AlertDialog(
      title: Text(
        widget.initial == null ? 'Nouveau bénéficiaire' : 'Modifier la fiche',
      ),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _name,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nom ou identifiant de la fiche',
                  hintText: 'Ex. Famille A-014',
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Ce champ est obligatoire.'
                    : null,
              ),
              const SizedBox(height: AppSpacing.sm),
              DropdownButtonFormField<BeneficiaryKind>(
                initialValue: _kind,
                decoration: const InputDecoration(labelText: 'Type'),
                items: [
                  for (final kind in BeneficiaryKind.values)
                    DropdownMenuItem(value: kind, child: Text(kind.label)),
                ],
                onChanged: (kind) {
                  if (kind != null) setState(() => _kind = kind);
                },
              ),
              if (isFamily) ...[
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _householdSize,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Nombre de personnes dans la famille',
                  ),
                  validator: (value) {
                    final count = int.tryParse(value ?? '');
                    return count == null || count < 1 || count > 50
                        ? 'Saisissez un nombre entre 1 et 50.'
                        : null;
                  },
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(onPressed: _save, child: const Text('Enregistrer')),
      ],
    );
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final now = DateTime.now();
    final count = _kind == BeneficiaryKind.person
        ? 1
        : int.parse(_householdSize.text);
    Navigator.pop(
      context,
      Beneficiary(
        id: widget.initial?.id ?? '',
        name: _name.text.trim(),
        kind: _kind,
        householdSize: count,
        isActive: widget.initial?.isActive ?? true,
        createdAt: widget.initial?.createdAt ?? now,
        updatedAt: now,
      ),
    );
  }
}
