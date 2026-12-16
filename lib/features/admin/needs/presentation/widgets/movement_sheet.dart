import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/errors/domain_exception.dart';
import '../../../../../core/theme/app_theme.dart';
import '../../../../../core/utils/formatters.dart';
import '../../../../beneficiaries/data/beneficiary_repository.dart';
import '../../../../beneficiaries/domain/beneficiary.dart';
import '../../../../needs/domain/entities/need.dart';
import '../../../../needs/domain/entities/need_transaction.dart';
import '../../../../needs/domain/services/need_validator.dart';
import '../../../../needs/domain/services/stock_rules.dart';
import '../../../../needs/presentation/providers/need_providers.dart';

/// Ouvre la feuille d'enregistrement d'un mouvement.
/// Retourne le mouvement enregistré, ou null si annulé.
Future<NeedTransaction?> showMovementSheet(
  BuildContext context, {
  required Need need,
  TransactionType initialType = TransactionType.received,
}) {
  return showModalBottomSheet<NeedTransaction>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => MovementSheet(need: need, initialType: initialType),
  );
}

/// Réception, distribution ou correction de stock (page 17).
///
/// Vérifie en direct les quantités disponibles et affiche l'état du stock
/// après le mouvement ; le bouton est désactivé si la règle est violée.
class MovementSheet extends ConsumerStatefulWidget {
  const MovementSheet({
    super.key,
    required this.need,
    this.initialType = TransactionType.received,
  });

  final Need need;
  final TransactionType initialType;

  @override
  ConsumerState<MovementSheet> createState() => _MovementSheetState();
}

class _MovementSheetState extends ConsumerState<MovementSheet> {
  late TransactionType _type = widget.initialType;
  final _quantity = TextEditingController();
  final _note = TextEditingController();
  String? _beneficiaryId;
  bool _saving = false;
  String? _serverError;

  @override
  void initState() {
    super.initState();
    _quantity.addListener(_refresh);
    _note.addListener(_refresh);
  }

  @override
  void dispose() {
    _quantity.dispose();
    _note.dispose();
    super.dispose();
  }

  void _refresh() => setState(() => _serverError = null);

  StockState get _current => StockState(
    received: widget.need.receivedQuantity,
    distributed: widget.need.distributedQuantity,
  );

  double? get _qty => NeedValidator.parseQuantity(_quantity.text);

  /// (état après mouvement, message d'erreur)
  (StockState?, String?) _simulate() {
    final q = _qty;
    if (_quantity.text.trim().isEmpty) return (null, null);
    if (q == null) return (null, 'Nombre invalide.');
    try {
      return (
        StockRules.apply(_current, _type, q, unit: widget.need.unit),
        null,
      );
    } on StockRuleException catch (e) {
      return (null, e.message);
    }
  }

  void _step(double delta) {
    final next = ((_qty ?? 0) + delta).clamp(0, double.infinity).toDouble();
    _quantity.text = Fmt.qty(next);
  }

  Future<void> _submit() async {
    setState(() => _saving = true);
    try {
      final tx = await ref
          .read(stockMovementServiceProvider)
          .record(
            needId: widget.need.id,
            type: _type,
            quantity: _qty!,
            note: _note.text,
            beneficiaryId: _beneficiaryId,
          );
      if (mounted) Navigator.of(context).pop(tx);
    } on DomainException catch (e) {
      if (mounted) setState(() => _serverError = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final need = widget.need;
    final beneficiaries = ref.watch(activeBeneficiariesProvider);
    final (after, ruleError) = _simulate();
    final noteRequired = _type.isCorrection;
    final noteMissing = noteRequired && _note.text.trim().isEmpty;
    final max = StockRules.maxQuantity(_current, _type);
    final beneficiarySelected = beneficiaries.maybeWhen(
      data: (items) =>
          items.any((beneficiary) => beneficiary.id == _beneficiaryId),
      orElse: () => false,
    );
    final beneficiaryMissing =
        _type == TransactionType.distributed && !beneficiarySelected;
    final canChooseBeneficiary = beneficiaries.maybeWhen(
      data: (items) => items.isNotEmpty,
      orElse: () => false,
    );
    final canSubmit =
        after != null && !noteMissing && !beneficiaryMissing && !_saving;
    final error = ruleError ?? _serverError;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              need.name,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              'Reçus ${Fmt.qty(need.receivedQuantity)} · distribués '
              '${Fmt.qty(need.distributedQuantity)} · en stock '
              '${Fmt.qty(need.availableStock)} ${need.unit}',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in TransactionType.values)
                  ChoiceChip(
                    avatar: Icon(movementIcon(t), size: 16),
                    label: Text(t.label),
                    selected: _type == t,
                    onSelected: (_) => setState(() {
                      _type = t;
                      if (t != TransactionType.distributed) {
                        _beneficiaryId = null;
                      }
                      _serverError = null;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (_type == TransactionType.distributed) ...[
              beneficiaries.when(
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: LinearProgressIndicator(),
                ),
                error: (error, stackTrace) => Text(
                  'Impossible de charger les bénéficiaires : $error',
                  style: TextStyle(color: scheme.error),
                ),
                data: (items) {
                  if (items.isEmpty) {
                    return const _Message(
                      text:
                          'Ajoutez une fiche bénéficiaire active avant '
                          'd’enregistrer une distribution.',
                      color: AppColors.error,
                      icon: CupertinoIcons.person_add,
                    );
                  }
                  final selectedId =
                      items.any(
                        (beneficiary) => beneficiary.id == _beneficiaryId,
                      )
                      ? _beneficiaryId
                      : null;
                  return DropdownButtonFormField<String>(
                    initialValue: selectedId,
                    decoration: const InputDecoration(
                      labelText: 'Bénéficiaire *',
                      helperText: 'Pour une famille, enregistrez une distribution par fiche.',
                    ),
                    items: [
                      for (final beneficiary in items)
                        DropdownMenuItem(
                          value: beneficiary.id,
                          child: Text(
                            _beneficiaryLabel(beneficiary),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (value) => setState(() {
                      _beneficiaryId = value;
                      _serverError = null;
                    }),
                  );
                },
              ),
              const SizedBox(height: 12),
            ],
            Row(
              children: [
                IconButton.outlined(
                  tooltip: 'Moins',
                  onPressed: () => _step(-1),
                  icon: const Icon(CupertinoIcons.minus),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _quantity,
                    autofocus: true,
                    textAlign: TextAlign.center,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                    ],
                    style: theme.textTheme.headlineSmall,
                    decoration: InputDecoration(
                      labelText: 'Quantité (${need.unit})',
                      helperText: max == null
                          ? null
                          : 'Maximum : ${Fmt.qty(max)} ${need.unit}',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                IconButton.outlined(
                  tooltip: 'Plus',
                  onPressed: () => _step(1),
                  icon: const Icon(CupertinoIcons.plus),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: noteRequired
                    ? 'Motif de la correction *'
                    : 'Note (facultative)',
                hintText: noteRequired
                    ? 'Ex. erreur de saisie, produits abîmés…'
                    : 'Ex. don de la boulangerie Al Baraka',
              ),
            ),
            const SizedBox(height: 14),
            if (error != null)
              _Message(
                text: error,
                color: scheme.error,
                icon: CupertinoIcons.exclamationmark_triangle,
              )
            else if (beneficiaryMissing && canChooseBeneficiary)
              _Message(
                text: 'Choisissez une personne ou une famille bénéficiaire.',
                color: scheme.error,
                icon: CupertinoIcons.exclamationmark_triangle,
              )
            else if (after != null)
              _Message(
                text:
                    'Après enregistrement : reçus ${Fmt.qty(after.received)}'
                    ' · distribués ${Fmt.qty(after.distributed)} · en stock '
                    '${Fmt.qty(after.available)} ${need.unit}',
                color: scheme.primary,
                icon: CupertinoIcons.checkmark_circle,
              ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: canSubmit ? _submit : null,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
              icon: _saving
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(CupertinoIcons.checkmark_alt),
              label: Text('Enregistrer : ${_type.label.toLowerCase()}'),
            ),
          ],
        ),
      ),
    );
  }
}

String _beneficiaryLabel(Beneficiary beneficiary) {
  final members = beneficiary.householdSize;
  return '${beneficiary.name} · ${beneficiary.kind.label}'
      '${beneficiary.kind == BeneficiaryKind.family ? ' · $members personnes' : ''}';
}

IconData movementIcon(TransactionType t) => switch (t) {
  TransactionType.received => CupertinoIcons.tray_arrow_down,
  TransactionType.distributed => CupertinoIcons.tray_arrow_up,
  TransactionType.adjustmentIn => CupertinoIcons.plus_circle,
  TransactionType.adjustmentOut => CupertinoIcons.minus_circle,
};

class _Message extends StatelessWidget {
  const _Message({required this.text, required this.color, required this.icon});

  final String text;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: TextStyle(color: color)),
          ),
        ],
      ),
    );
  }
}
