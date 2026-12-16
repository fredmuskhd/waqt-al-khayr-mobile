import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../auth/data/auth_providers.dart';
import '../../auth/domain/user_profile.dart';
import '../data/donor_repository.dart';

class DonorsPage extends ConsumerWidget {
  const DonorsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final campaigns = ref.watch(donorCampaignsProvider);
    final profile = ref.watch(authSessionProvider).asData?.value.profile;
    final canPledge = profile?.roles.contains(UserRole.donor) == true;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      Row(
                        children: [
                          const Icon(
                            CupertinoIcons.heart_fill,
                            color: AppColors.forest,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Text(
                            canPledge
                                ? 'Donner avec intention'
                                : 'Campagnes solidaires',
                            style: AppTypography.headlineMedium,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        canPledge
                            ? 'Choisissez un besoin concret et indiquez la quantité que vous souhaitez offrir. Votre promesse reste distincte des dons effectivement reçus.'
                            : 'Découvrez les campagnes publiées et les besoins soutenus par la communauté.',
                        style: AppTypography.bodyMedium,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      campaigns.when(
                        loading: () => const Center(
                          child: Padding(
                            padding: EdgeInsets.all(AppSpacing.xl),
                            child: CircularProgressIndicator(),
                          ),
                        ),
                        error: (error, _) => _LoadError(
                          error: error,
                          onRetry: () => ref.invalidate(donorCampaignsProvider),
                        ),
                        data: (items) {
                          if (items.isEmpty) {
                            return const AppEmptyState(
                              icon: CupertinoIcons.heart,
                              title: 'Aucune campagne ouverte',
                              message:
                                  'Les campagnes ouvertes aux contributions apparaîtront ici.',
                            );
                          }
                          return Column(
                            children: items
                                .map(
                                  (campaign) => _CampaignCard(
                                    campaign: campaign,
                                    onTap: () => _showNeeds(
                                      context,
                                      ref,
                                      campaign,
                                      canPledge: canPledge,
                                    ),
                                  ),
                                )
                                .toList(),
                          );
                        },
                      ),
                    ]),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showNeeds(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> campaign, {
    required bool canPledge,
  }) {
    final campaignId = campaign['id'] as String;
    final campaignTitle = _campaignTitle(campaign);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .72,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(campaignTitle, style: AppTypography.headlineMedium),
                const SizedBox(height: AppSpacing.xs),
                const Text(
                  'Besoins à soutenir',
                  style: AppTypography.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.md),
                Expanded(
                  child: StreamBuilder<List<Map<String, dynamic>>>(
                    stream: ref
                        .read(donorRepositoryProvider)
                        .watchCampaignNeeds(campaignId),
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return Center(
                          child: Text(
                            'Impossible de charger les besoins : ${snapshot.error}',
                          ),
                        );
                      }
                      if (!snapshot.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final needs = snapshot.data!;
                      if (needs.isEmpty) {
                        return const AppEmptyState(
                          title: 'Aucun besoin publié',
                          message:
                              'Les besoins de cette campagne seront bientôt disponibles.',
                        );
                      }
                      return ListView.separated(
                        itemCount: needs.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, index) {
                          final need = needs[index];
                          final needId = need['id'] as String;
                          final title =
                              _string(need['title']) ??
                              _string(need['name']) ??
                              'Besoin solidaire';
                          final unit = _string(need['unit']) ?? 'unité(s)';
                          return StreamBuilder<double>(
                            stream: ref
                                .read(donorRepositoryProvider)
                                .watchAvailableQuantity(needId),
                            builder: (context, availability) {
                              final available = availability.data;
                              final received = _receivedQuantity(need);
                              final subtitle = availability.hasError
                                  ? 'Quantité indisponible'
                                  : available == null
                                  ? 'Calcul de la quantité disponible…'
                                  : '${_formatQuantity(available)} $unit disponibles'
                                        '${received == null ? '' : ' · ${_formatQuantity(received)} déjà reçus'}';
                              return Card(
                                child: ListTile(
                                  leading: const Icon(
                                    CupertinoIcons.cube_box,
                                    color: AppColors.forest,
                                  ),
                                  title: Text(title),
                                  subtitle: Text(subtitle),
                                  trailing: canPledge
                                      ? const Icon(
                                          CupertinoIcons.chevron_right,
                                          size: 18,
                                        )
                                      : null,
                                  onTap: !canPledge
                                      ? null
                                      : () {
                                          if (available == null) {
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  'Promesse impossible : ${availability.error ?? 'quantité indisponible'}.',
                                                ),
                                              ),
                                            );
                                            return;
                                          }
                                          _pledge(
                                            context,
                                            ref,
                                            campaignId: campaignId,
                                            campaignTitle: campaignTitle,
                                            needId: needId,
                                            needTitle: title,
                                            unit: unit,
                                          );
                                        },
                                ),
                              );
                            },
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _pledge(
    BuildContext context,
    WidgetRef ref, {
    required String campaignId,
    required String campaignTitle,
    required String needId,
    required String needTitle,
    required String unit,
  }) async {
    final double available;
    try {
      available = await ref
          .read(donorRepositoryProvider)
          .getAvailableQuantity(needId);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Quantité indisponible : $error')),
        );
      }
      return;
    }
    if (!context.mounted) return;
    if (available <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ce besoin est déjà entièrement promis.')),
      );
      return;
    }
    final quantity = await showDialog<double>(
      context: context,
      builder: (context) => _PledgeQuantityDialog(
        title: needTitle,
        unit: unit,
        available: available,
      ),
    );
    if (quantity == null || !context.mounted) return;
    try {
      await ref
          .read(donorRepositoryProvider)
          .makePledge(
            campaignId: campaignId,
            campaignTitle: campaignTitle,
            needId: needId,
            needTitle: needTitle,
            quantity: quantity,
            unit: unit,
          );
      if (context.mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Votre promesse a bien été enregistrée.'),
          ),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Enregistrement impossible : $error')),
        );
      }
    }
  }

  static String _campaignTitle(Map<String, dynamic> campaign) =>
      _string(campaign['title']) ?? _string(campaign['name']) ?? 'Campagne';

  static String? _string(Object? value) =>
      value is String && value.trim().isNotEmpty ? value.trim() : null;

  static double? _receivedQuantity(Map<String, dynamic> need) {
    final received = need['receivedQuantity'];
    if (received is num && received >= 0) return received.toDouble();
    final target = need['targetQuantity'];
    final remaining = need['remainingQuantity'];
    if (target is num && remaining is num && target >= remaining) {
      return (target - remaining).toDouble();
    }
    return null;
  }

  static String _formatQuantity(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value
            .toStringAsFixed(2)
            .replaceFirst(RegExp(r'0+$'), '')
            .replaceFirst(RegExp(r'\.$'), '');
}

class _PledgeQuantityDialog extends StatefulWidget {
  const _PledgeQuantityDialog({
    required this.title,
    required this.unit,
    required this.available,
  });

  final String title;
  final String unit;
  final double available;

  @override
  State<_PledgeQuantityDialog> createState() => _PledgeQuantityDialogState();
}

class _PledgeQuantityDialogState extends State<_PledgeQuantityDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _quantity = TextEditingController(
    text: widget.available < 1 ? _format(widget.available) : '1',
  );

  @override
  void dispose() {
    _quantity.dispose();
    super.dispose();
  }

  double? get _parsed =>
      double.tryParse(_quantity.text.trim().replaceAll(',', '.'));

  void _adjust(double delta) {
    final current = _parsed ?? 0;
    final next = (current + delta).clamp(0, widget.available).toDouble();
    _quantity.text = _format(next);
    _formKey.currentState?.validate();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Disponible : ${_format(widget.available)} ${widget.unit}',
            style: AppTypography.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              IconButton(
                tooltip: 'Diminuer',
                onPressed: (_parsed ?? 0) > 0 ? () => _adjust(-1) : null,
                icon: const Icon(CupertinoIcons.minus_circle),
              ),
              Expanded(
                child: TextFormField(
                  controller: _quantity,
                  autofocus: true,
                  textAlign: TextAlign.center,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Quantité',
                    suffixText: widget.unit,
                  ),
                  onChanged: (_) => setState(() {}),
                  validator: (value) {
                    final parsed = double.tryParse(
                      (value ?? '').trim().replaceAll(',', '.'),
                    );
                    if (parsed == null || !parsed.isFinite || parsed <= 0) {
                      return 'Saisissez une quantité supérieure à zéro.';
                    }
                    if (parsed > widget.available) {
                      return 'Maximum disponible : ${_format(widget.available)}.';
                    }
                    return null;
                  },
                ),
              ),
              IconButton(
                tooltip: 'Augmenter',
                onPressed: (_parsed ?? 0) < widget.available
                    ? () => _adjust(1)
                    : null,
                icon: const Icon(CupertinoIcons.add_circled),
              ),
            ],
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Retour'),
      ),
      FilledButton(
        onPressed: () {
          if (!_formKey.currentState!.validate()) return;
          Navigator.pop(context, _parsed);
        },
        child: const Text('Confirmer'),
      ),
    ],
  );

  static String _format(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value
            .toStringAsFixed(2)
            .replaceFirst(RegExp(r'0+$'), '')
            .replaceFirst(RegExp(r'\.$'), '');
}

class _CampaignCard extends StatelessWidget {
  const _CampaignCard({required this.campaign, required this.onTap});

  final Map<String, dynamic> campaign;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final title = DonorsPage._campaignTitle(campaign);
    final description = campaign['description'];
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: const Color(0xFFE9F5EF),
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
                child: const Icon(
                  CupertinoIcons.heart_fill,
                  color: AppColors.forest,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppTypography.titleLarge),
                    if (description is String && description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodyMedium,
                      ),
                    ],
                  ],
                ),
              ),
              const Icon(
                CupertinoIcons.chevron_right,
                color: AppColors.muted,
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        'Impossible de charger les campagnes : $error',
        style: const TextStyle(color: AppColors.error),
      ),
      TextButton.icon(
        onPressed: onRetry,
        icon: const Icon(CupertinoIcons.refresh),
        label: const Text('Réessayer'),
      ),
    ],
  );
}
