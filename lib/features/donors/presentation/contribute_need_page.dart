import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/data/auth_providers.dart';
import '../../auth/domain/user_profile.dart';
import '../data/donor_repository.dart';

class ContributeNeedPage extends ConsumerWidget {
  const ContributeNeedPage({
    required this.campaignId,
    required this.needId,
    super.key,
  });

  final String campaignId;
  final String needId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final campaigns = ref.watch(donorCampaignsProvider);
    final canPledge =
        ref
            .watch(authSessionProvider)
            .asData
            ?.value
            .profile
            ?.roles
            .contains(UserRole.donor) ==
        true;

    return Scaffold(
      appBar: AppBar(title: const Text('Contribuer à un besoin')),
      body: campaigns.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('La campagne ne peut pas être chargée.'),
                TextButton(
                  onPressed: () => ref.invalidate(donorCampaignsProvider),
                  child: const Text('Réessayer'),
                ),
              ],
            ),
          ),
        ),
        data: (items) {
          final campaign = items
              .where((item) => item['id'] == campaignId)
              .firstOrNull;
          if (campaign == null) {
            return const Center(
              child: Text('Cette campagne n’est plus disponible.'),
            );
          }
          final campaignTitle =
              _displayName(campaign['title']) ??
              _displayName(campaign['name']) ??
              'Campagne solidaire';

          return StreamBuilder<List<Map<String, dynamic>>>(
            stream: ref
                .read(donorRepositoryProvider)
                .watchCampaignNeeds(campaignId),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: Text(
                    'Les besoins ne peuvent pas être chargés : ${snapshot.error}',
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final need = snapshot.data!
                  .where((item) => item['id'] == needId)
                  .firstOrNull;
              if (need == null) {
                return const Center(
                  child: Text('Ce besoin n’est plus ouvert aux contributions.'),
                );
              }
              final needTitle =
                  _displayName(need['title']) ??
                  _displayName(need['name']) ??
                  'Besoin solidaire';
              final unit = _displayName(need['unit']) ?? 'unité(s)';
              return _ContributionForm(
                campaignId: campaignId,
                campaignTitle: campaignTitle,
                needId: needId,
                needTitle: needTitle,
                unit: unit,
                canPledge: canPledge,
              );
            },
          );
        },
      ),
    );
  }

  static String? _displayName(Object? value) =>
      value is String && value.trim().isNotEmpty ? value.trim() : null;
}

class _ContributionForm extends ConsumerStatefulWidget {
  const _ContributionForm({
    required this.campaignId,
    required this.campaignTitle,
    required this.needId,
    required this.needTitle,
    required this.unit,
    required this.canPledge,
  });

  final String campaignId;
  final String campaignTitle;
  final String needId;
  final String needTitle;
  final String unit;
  final bool canPledge;

  @override
  ConsumerState<_ContributionForm> createState() => _ContributionFormState();
}

class _ContributionFormState extends ConsumerState<_ContributionForm> {
  final _formKey = GlobalKey<FormState>();
  final _quantityController = TextEditingController(text: '1');
  bool _saving = false;

  @override
  void dispose() {
    _quantityController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<double>(
      stream: ref
          .read(donorRepositoryProvider)
          .watchAvailableQuantity(widget.needId),
      builder: (context, availability) {
        final available = availability.data;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                Text(
                  widget.campaignTitle,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  widget.needTitle,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                if (availability.hasError)
                  Text(
                    'Quantité indisponible : ${availability.error}',
                    style: const TextStyle(color: AppColors.error),
                  )
                else
                  Text(
                    available == null
                        ? 'Calcul de la quantité disponible…'
                        : 'Disponible : ${_formatQuantity(available)} ${widget.unit}',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                const SizedBox(height: AppSpacing.lg),
                if (!widget.canPledge)
                  const Text('Cette action est réservée aux comptes donateurs.')
                else
                  Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          controller: _quantityController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Quantité à promettre',
                            suffixText: widget.unit,
                            prefixIcon: const Icon(CupertinoIcons.cube_box),
                          ),
                          validator: (value) {
                            final quantity = double.tryParse(
                              (value ?? '').trim().replaceAll(',', '.'),
                            );
                            if (quantity == null ||
                                !quantity.isFinite ||
                                quantity <= 0) {
                              return 'Saisissez une quantité supérieure à zéro.';
                            }
                            if (available == null || quantity > available) {
                              return 'La quantité dépasse le stock disponible.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: AppSpacing.md),
                        FilledButton.icon(
                          onPressed:
                              _saving || available == null || available <= 0
                              ? null
                              : () => _submit(available),
                          icon: _saving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(CupertinoIcons.heart_fill),
                          label: const Text('Confirmer ma promesse'),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _submit(double available) async {
    if (!_formKey.currentState!.validate()) return;
    final quantity = double.parse(
      _quantityController.text.trim().replaceAll(',', '.'),
    );
    if (quantity > available) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(donorRepositoryProvider)
          .makePledge(
            campaignId: widget.campaignId,
            campaignTitle: widget.campaignTitle,
            needId: widget.needId,
            needTitle: widget.needTitle,
            quantity: quantity,
            unit: widget.unit,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Votre promesse a bien été enregistrée.')),
      );
      context.go(AppRoutes.actions);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Enregistrement impossible : $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  static String _formatQuantity(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value
            .toStringAsFixed(2)
            .replaceFirst(RegExp(r'0+$'), '')
            .replaceFirst(RegExp(r'\.$'), '');
}
