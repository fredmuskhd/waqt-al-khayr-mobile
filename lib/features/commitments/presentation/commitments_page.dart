import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../attendance/data/attendance_repository.dart';
import '../../commitments/data/commitment_repository.dart';
import '../../commitments/domain/commitment.dart';
import '../../campaigns/domain/entities/campaign_overview.dart';
import '../../campaigns/presentation/providers/campaign_providers.dart';
import '../../volunteer_slots/data/volunteer_slot_repository.dart';
import '../../volunteer_slots/domain/volunteer_slot.dart';
import 'commitment_tile.dart';

class CommitmentsPage extends ConsumerStatefulWidget {
  const CommitmentsPage({super.key});

  @override
  ConsumerState<CommitmentsPage> createState() => _CommitmentsPageState();
}

class _CommitmentsPageState extends ConsumerState<CommitmentsPage> {
  int _section = 0;
  String _filter = 'Tous';
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final commitments = ref.watch(allCommitmentsProvider);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Engagements',
                                  style: AppTypography.headlineLarge,
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                const Text(
                                  'Suivez les promesses, les missions et les présences.',
                                  style: AppTypography.bodyMedium,
                                ),
                              ],
                            ),
                          ),
                          IconButton.filledTonal(
                            tooltip: 'Scanner les présences',
                            onPressed: () =>
                                context.push('/admin/attendance/scan'),
                            icon: const Icon(CupertinoIcons.qrcode_viewfinder),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      SegmentedButton<int>(
                        segments: const [
                          ButtonSegment(
                            value: 0,
                            icon: Icon(CupertinoIcons.person_2),
                            label: Text('Engagements'),
                          ),
                          ButtonSegment(
                            value: 1,
                            icon: Icon(CupertinoIcons.calendar),
                            label: Text('Créneaux'),
                          ),
                        ],
                        selected: {_section},
                        onSelectionChanged: (value) =>
                            setState(() => _section = value.first),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      if (_section == 0) ...[
                        TextField(
                          onChanged: (value) => setState(
                            () => _query = value.trim().toLowerCase(),
                          ),
                          decoration: InputDecoration(
                            hintText: 'Rechercher par nom, campagne ou besoin',
                            prefixIcon: const Icon(CupertinoIcons.search),
                            suffixIcon: IconButton(
                              tooltip: 'Filtrer les engagements',
                              onPressed: _showFilterSheet,
                              icon: Badge(
                                isLabelVisible: _filter != 'Tous',
                                label: const Text('1'),
                                child: const Icon(
                                  CupertinoIcons.slider_horizontal_3,
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (_filter != 'Tous')
                          Padding(
                            padding: const EdgeInsets.only(top: AppSpacing.xs),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: InputChip(
                                label: Text(_filterLabel(_filter)),
                                onDeleted: () =>
                                    setState(() => _filter = 'Tous'),
                              ),
                            ),
                          ),
                        const SizedBox(height: AppSpacing.md),
                        commitments.when(
                          loading: () => const Center(
                            child: Padding(
                              padding: EdgeInsets.all(AppSpacing.xl),
                              child: CircularProgressIndicator(),
                            ),
                          ),
                          error: (error, _) => _LoadError(
                            error: error,
                            onRetry: () =>
                                ref.invalidate(allCommitmentsProvider),
                          ),
                          data: (items) {
                            final filtered = items.where(_matches).toList();
                            if (filtered.isEmpty) {
                              return const AppEmptyState(
                                icon: CupertinoIcons.person_2,
                                title: 'Aucun engagement correspondant',
                                message:
                                    'Les nouveaux dons promis et réservations apparaîtront ici.',
                              );
                            }
                            return Column(
                              children: filtered
                                  .map(
                                    (commitment) => CommitmentTile(
                                      commitment: commitment,
                                      showQrCode: false,
                                      onUpdateStatus: (status) =>
                                          _updateStatus(commitment, status),
                                      onAttendance:
                                          commitment.type ==
                                                  CommitmentType.volunteer &&
                                              commitment.status ==
                                                  CommitmentStatus.confirmed
                                          ? () => context.push(
                                              '/admin/attendance/${commitment.id}',
                                            )
                                          : null,
                                      onDetails: () => context.push(
                                        '/admin/engagements/${commitment.id}',
                                      ),
                                    ),
                                  )
                                  .toList(),
                            );
                          },
                        ),
                      ] else
                        _SlotsAdminPanel(ref: ref),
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

  Future<void> _showFilterSheet() async {
    final filters = [
      'Tous',
      'Dons',
      'Missions',
      'À traiter',
      ...CommitmentStatus.values.map((status) => status.name),
    ];
    final selected = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Filtrer les engagements', style: AppTypography.titleLarge),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: filters
                  .map(
                    (filter) => ChoiceChip(
                      label: Text(_filterLabel(filter)),
                      selected: _filter == filter,
                      onSelected: (_) => Navigator.of(context).pop(filter),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    );
    if (selected == null || !mounted) return;
    setState(() => _filter = selected);
  }

  bool _matches(Commitment item) {
    final matchesFilter = switch (_filter) {
      'Dons' => item.type == CommitmentType.donation,
      'Missions' => item.type == CommitmentType.volunteer,
      'À traiter' =>
        item.status == CommitmentStatus.pending ||
            item.status == CommitmentStatus.waitlisted,
      'pending' => item.status == CommitmentStatus.pending,
      'confirmed' => item.status == CommitmentStatus.confirmed,
      'waitlisted' => item.status == CommitmentStatus.waitlisted,
      'completed' => item.status == CommitmentStatus.completed,
      'cancelled' => item.status == CommitmentStatus.cancelled,
      'rejected' => item.status == CommitmentStatus.rejected,
      'noShow' => item.status == CommitmentStatus.noShow,
      _ => true,
    };
    if (!matchesFilter) return false;
    if (_query.isEmpty) return true;
    return [
      item.userName,
      item.campaignTitle,
      item.needTitle ?? '',
      item.slotTitle ?? '',
    ].any((value) => value.toLowerCase().contains(_query));
  }

  String _filterLabel(String value) => switch (value) {
    'pending' => 'En attente',
    'confirmed' => 'Confirmés',
    'waitlisted' => 'Liste d’attente',
    'completed' => 'Terminés',
    'cancelled' => 'Annulés',
    'rejected' => 'Refusés',
    'noShow' => 'Absents',
    _ => value,
  };

  Future<void> _updateStatus(
    Commitment commitment,
    CommitmentStatus status,
  ) async {
    if (status == CommitmentStatus.cancelled &&
        commitment.type == CommitmentType.volunteer) {
      try {
        await ref
            .read(commitmentRepositoryProvider)
            .cancelAsAdmin(commitment.id);
      } catch (error) {
        if (mounted) _showMessage('Mise à jour impossible : $error');
      }
      return;
    }
    if (status == CommitmentStatus.noShow) {
      try {
        await ref.read(attendanceRepositoryProvider).markAbsent(commitment.id);
      } catch (error) {
        if (mounted) _showMessage('Mise à jour impossible : $error');
      }
      return;
    }
    if (status == CommitmentStatus.rejected &&
        commitment.type == CommitmentType.volunteer) {
      try {
        await ref
            .read(commitmentRepositoryProvider)
            .rejectAsAdmin(commitment.id);
      } catch (error) {
        if (mounted) _showMessage('Mise à jour impossible : $error');
      }
      return;
    }
    try {
      await ref
          .read(commitmentRepositoryProvider)
          .updateStatus(commitment.id, status);
    } catch (error) {
      if (mounted) _showMessage('Mise à jour impossible : $error');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

class _SlotsAdminPanel extends StatelessWidget {
  const _SlotsAdminPanel({required this.ref});

  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    final repository = ref.read(volunteerSlotRepositoryProvider);
    return StreamBuilder<List<VolunteerSlot>>(
      stream: repository.watchAll(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _LoadError(
            error: snapshot.error!,
            onRetry: () => ref.invalidate(volunteerSlotRepositoryProvider),
          );
        }
        if (!snapshot.hasData) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(AppSpacing.xl),
              child: CircularProgressIndicator(),
            ),
          );
        }
        final slots = snapshot.data!;
        return Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: () => _editSlot(context, ref, null),
                icon: const Icon(CupertinoIcons.add),
                label: const Text('Créer un créneau'),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (slots.isEmpty)
              const AppEmptyState(
                icon: CupertinoIcons.calendar,
                title: 'Aucun créneau créé',
                message: 'Créez un créneau pour ouvrir une mission bénévole.',
              )
            else
              ...slots.map(
                (slot) => Card(
                  margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: ListTile(
                    leading: Icon(
                      slot.isOpen
                          ? CupertinoIcons.calendar_badge_plus
                          : CupertinoIcons.calendar_badge_minus,
                      color: slot.isOpen ? AppColors.forest : AppColors.muted,
                    ),
                    title: Text(slot.title),
                    subtitle: Text(
                      '${slot.campaignTitle} · ${slot.reservedCount}/${slot.capacity} places · '
                      '${_date(slot.startsAt)}${slot.isOpen ? '' : ' · Fermé'}',
                    ),
                    onTap: () => _showReservations(context, ref, slot),
                    trailing: PopupMenuButton<String>(
                      onSelected: (action) {
                        if (action == 'edit') _editSlot(context, ref, slot);
                        if (action == 'close') _closeSlot(context, ref, slot);
                        if (action == 'delete') _deleteSlot(context, ref, slot);
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem(
                          value: 'edit',
                          child: Text('Modifier'),
                        ),
                        if (slot.isOpen)
                          const PopupMenuItem(
                            value: 'close',
                            child: Text('Fermer les inscriptions'),
                          ),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text('Supprimer si sans historique'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Future<void> _editSlot(
    BuildContext context,
    WidgetRef ref,
    VolunteerSlot? slot,
  ) async {
    final result = await showDialog<_SlotFormResult>(
      context: context,
      builder: (context) => _SlotEditorDialog(slot: slot),
    );
    if (result == null) return;
    try {
      final repository = ref.read(volunteerSlotRepositoryProvider);
      if (slot == null) {
        await repository.create(
          VolunteerSlot(
            id: '',
            campaignId: result.campaignId,
            campaignTitle: result.campaignTitle,
            title: result.title,
            startsAt: result.startsAt,
            endsAt: result.endsAt,
            capacity: result.capacity,
            reservedCount: 0,
            isOpen: true,
            requiredSkills: result.requiredSkills,
            locationName: result.locationName,
            description: result.description,
          ),
        );
      } else {
        await repository.update(
          slotId: slot.id,
          title: result.title,
          startsAt: result.startsAt,
          endsAt: result.endsAt,
          capacity: result.capacity,
          locationName: result.locationName,
          description: result.description,
          requiredSkills: result.requiredSkills,
          isOpen: result.isOpen,
        );
      }
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Créneau enregistré.')));
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Enregistrement impossible : $error')),
        );
      }
    }
  }

  Future<void> _closeSlot(
    BuildContext context,
    WidgetRef ref,
    VolunteerSlot slot,
  ) async {
    try {
      await ref.read(volunteerSlotRepositoryProvider).close(slot.id);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Fermeture impossible : $error')),
        );
      }
    }
  }

  Future<void> _deleteSlot(
    BuildContext context,
    WidgetRef ref,
    VolunteerSlot slot,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer ce créneau ?'),
        content: const Text(
          'Un créneau ayant des réservations ou un historique ne peut pas être supprimé. Vous pourrez alors simplement fermer ses inscriptions.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Garder'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(volunteerSlotRepositoryProvider).delete(slot.id);
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Créneau supprimé.')));
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Suppression impossible : $error')),
        );
      }
    }
  }

  void _showReservations(
    BuildContext context,
    WidgetRef ref,
    VolunteerSlot slot,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .75,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(slot.title, style: AppTypography.headlineMedium),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '${slot.reservedCount}/${slot.capacity} places réservées · '
                  '${slot.capacity - slot.reservedCount} place(s) disponible(s)',
                  style: AppTypography.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.md),
                Expanded(
                  child: StreamBuilder<List<Commitment>>(
                    stream: ref
                        .read(commitmentRepositoryProvider)
                        .watchForSlot(slot.id),
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return Center(
                          child: Text(
                            'Impossible de charger les réservations : ${snapshot.error}',
                          ),
                        );
                      }
                      if (!snapshot.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final entries = snapshot.data!;
                      if (entries.isEmpty) {
                        return const AppEmptyState(
                          icon: CupertinoIcons.person_2,
                          title: 'Aucune réservation',
                          message:
                              'Les bénévoles inscrits apparaîtront ici dans leur ordre d’inscription.',
                        );
                      }
                      return ListView.builder(
                        itemCount: entries.length,
                        itemBuilder: (context, index) {
                          final entry = entries[index];
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(
                                  top: AppSpacing.md,
                                  right: AppSpacing.sm,
                                ),
                                child: CircleAvatar(
                                  radius: 15,
                                  backgroundColor:
                                      entry.status ==
                                          CommitmentStatus.waitlisted
                                      ? const Color(0xFFFFF5E5)
                                      : const Color(0xFFE9F5EF),
                                  child: switch (entry.status) {
                                    CommitmentStatus.waitlisted => Text(
                                      '${entries.take(index).where((item) => item.status == CommitmentStatus.waitlisted).length + 1}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    CommitmentStatus.confirmed => const Icon(
                                      CupertinoIcons.check_mark,
                                      size: 15,
                                      color: AppColors.forest,
                                    ),
                                    _ => Icon(
                                      CupertinoIcons.clock,
                                      size: 15,
                                      color: AppColors.muted,
                                    ),
                                  },
                                ),
                              ),
                              Expanded(
                                child: CommitmentTile(
                                  commitment: entry,
                                  showQrCode: false,
                                  onDetails: () => context.push(
                                    '/admin/engagements/${entry.id}',
                                  ),
                                ),
                              ),
                            ],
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

  static String _date(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
}

class _SlotFormResult {
  const _SlotFormResult({
    required this.campaignId,
    required this.campaignTitle,
    required this.title,
    required this.startsAt,
    required this.endsAt,
    required this.capacity,
    required this.locationName,
    required this.description,
    required this.requiredSkills,
    required this.isOpen,
  });

  final String campaignId;
  final String campaignTitle;
  final String title;
  final DateTime startsAt;
  final DateTime endsAt;
  final int capacity;
  final String locationName;
  final String description;
  final List<String> requiredSkills;
  final bool isOpen;
}

class _SlotEditorDialog extends ConsumerStatefulWidget {
  const _SlotEditorDialog({required this.slot});

  final VolunteerSlot? slot;

  @override
  ConsumerState<_SlotEditorDialog> createState() => _SlotEditorDialogState();
}

class _SlotEditorDialogState extends ConsumerState<_SlotEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late String? _campaignId = widget.slot?.campaignId;
  late String? _campaignTitle = widget.slot?.campaignTitle;
  late final _title = TextEditingController(text: widget.slot?.title ?? '');
  late final _location = TextEditingController(
    text: widget.slot?.locationName ?? '',
  );
  late final _description = TextEditingController(
    text: widget.slot?.description ?? '',
  );
  late final _skills = TextEditingController(
    text: widget.slot?.requiredSkills.join(', ') ?? '',
  );
  late final _capacity = TextEditingController(
    text: '${widget.slot?.capacity ?? 1}',
  );
  late DateTime _startsAt =
      widget.slot?.startsAt ?? DateTime.now().add(const Duration(days: 1));
  late DateTime _endsAt =
      widget.slot?.endsAt ??
      DateTime.now().add(const Duration(days: 1, hours: 2));
  late bool _isOpen = widget.slot?.isOpen ?? true;

  @override
  void dispose() {
    _title.dispose();
    _location.dispose();
    _description.dispose();
    _skills.dispose();
    _capacity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final campaigns = ref.watch(adminCampaignsProvider);
    return AlertDialog(
      title: Text(
        widget.slot == null ? 'Nouveau créneau' : 'Modifier le créneau',
      ),
      content: SizedBox(
        width: 460,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _campaignField(campaigns),
                _field(_title, 'Nom de la mission'),
                _field(_location, 'Lieu'),
                _field(_description, 'Description', required: false),
                _field(
                  _skills,
                  'Compétences requises (séparées par des virgules)',
                  required: false,
                ),
                _field(
                  _capacity,
                  'Nombre de places',
                  keyboardType: TextInputType.number,
                  validator: (value) {
                    final count = int.tryParse(value ?? '');
                    if (count == null || count < 1) {
                      return 'Indiquez au moins une place.';
                    }
                    if (widget.slot != null &&
                        count < widget.slot!.reservedCount) {
                      return 'Il reste ${widget.slot!.reservedCount} réservations.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
                _DateButton(
                  label: 'Début',
                  value: _startsAt,
                  onPressed: () => _pickDateTime(true),
                ),
                _DateButton(
                  label: 'Fin',
                  value: _endsAt,
                  onPressed: () => _pickDateTime(false),
                ),
                if (widget.slot != null)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Inscriptions ouvertes'),
                    value: _isOpen,
                    onChanged: (value) => setState(() => _isOpen = value),
                  ),
              ],
            ),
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

  Widget _campaignField(AsyncValue<List<CampaignOverview>> campaigns) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: widget.slot == null
          ? _campaignSelector(campaigns)
          : InputDecorator(
              decoration: const InputDecoration(labelText: 'Campagne'),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(widget.slot!.campaignTitle),
              ),
            ),
    );
  }

  Widget _campaignSelector(AsyncValue<List<CampaignOverview>> campaigns) {
    return campaigns.when(
      loading: () => const LinearProgressIndicator(),
      error: (error, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Impossible de charger les campagnes : $error',
            style: const TextStyle(color: AppColors.error),
          ),
          TextButton(
            onPressed: () => ref.invalidate(adminCampaignsProvider),
            child: const Text('Réessayer'),
          ),
        ],
      ),
      data: (items) {
        final options = <({String id, String title})>[
          for (final item in items)
            if (item.campaign.status.acceptsCommitments)
              (id: item.campaign.id, title: item.campaign.title),
        ];
        if (options.isEmpty) {
          return const Text(
            'Aucune campagne en cours. Activez une campagne avant de créer une mission.',
          );
        }
        final selectedId = options.any((item) => item.id == _campaignId)
            ? _campaignId
            : null;
        return DropdownButtonFormField<String>(
          key: ValueKey(options.map((item) => item.id).join('|')),
          initialValue: selectedId,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Campagne *'),
          items: [
            for (final item in options)
              DropdownMenuItem(
                value: item.id,
                child: Text(item.title, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (value) {
            if (value == null) return;
            setState(() {
              _campaignId = value;
              _campaignTitle = options
                  .firstWhere((item) => item.id == value)
                  .title;
            });
          },
          validator: (value) =>
              value == null ? 'Sélectionnez une campagne.' : null,
        );
      },
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool required = true,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        maxLines: label == 'Description' ? 3 : 1,
        decoration: InputDecoration(labelText: label),
        validator:
            validator ??
            (value) => required && (value == null || value.trim().isEmpty)
                ? 'Ce champ est requis.'
                : null,
      ),
    );
  }

  Future<void> _pickDateTime(bool start) async {
    final current = start ? _startsAt : _endsAt;
    final date = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (time == null || !mounted) return;
    setState(() {
      final updated = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
      if (start) {
        _startsAt = updated;
      } else {
        _endsAt = updated;
      }
    });
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    if (_campaignId == null || _campaignTitle == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sélectionnez une campagne disponible.')),
      );
      return;
    }
    if (!_endsAt.isAfter(_startsAt)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('La fin doit être après le début.')),
      );
      return;
    }
    Navigator.pop(
      context,
      _SlotFormResult(
        campaignId: _campaignId!,
        campaignTitle: _campaignTitle!,
        title: _title.text.trim(),
        startsAt: _startsAt,
        endsAt: _endsAt,
        capacity: int.parse(_capacity.text),
        locationName: _location.text.trim(),
        description: _description.text.trim(),
        requiredSkills: _skills.text
            .split(',')
            .map((skill) => skill.trim())
            .where((skill) => skill.isNotEmpty)
            .toSet()
            .toList(),
        isOpen: _isOpen,
      ),
    );
  }
}

class _DateButton extends StatelessWidget {
  const _DateButton({
    required this.label,
    required this.value,
    required this.onPressed,
  });

  final String label;
  final DateTime value;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    subtitle: Text(
      '${value.day.toString().padLeft(2, '0')}/'
      '${value.month.toString().padLeft(2, '0')}/${value.year} · '
      '${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}',
    ),
    trailing: const Icon(CupertinoIcons.calendar),
    onTap: onPressed,
  );
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        'Impossible de charger les engagements : $error',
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
