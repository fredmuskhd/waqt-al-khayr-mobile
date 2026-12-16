import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/services/campaign_query.dart';
import '../providers/campaign_providers.dart';
import 'campaign_visuals.dart';

typedef FilterProvider = NotifierProvider<CampaignFilterNotifier, CampaignFilter>;

/// Champ de recherche relié à un provider de filtres.
class CampaignSearchField extends ConsumerStatefulWidget {
  const CampaignSearchField({super.key, required this.filterProvider});

  final FilterProvider filterProvider;

  @override
  ConsumerState<CampaignSearchField> createState() =>
      _CampaignSearchFieldState();
}

class _CampaignSearchFieldState extends ConsumerState<CampaignSearchField> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: ref.read(widget.filterProvider).query,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Garde le champ synchronisé si le filtre est réinitialisé ailleurs.
    ref.listen(widget.filterProvider.select((f) => f.query), (_, next) {
      if (next != _controller.text) _controller.text = next;
    });
    final scheme = Theme.of(context).colorScheme;
    return TextField(
      controller: _controller,
      textInputAction: TextInputAction.search,
      onChanged: ref.read(widget.filterProvider.notifier).setQuery,
      decoration: InputDecoration(
        hintText: 'Rechercher une campagne, un lieu, un besoin…',
        prefixIcon: const Icon(CupertinoIcons.search),
        suffixIcon: ValueListenableBuilder(
          valueListenable: _controller,
          builder: (context, value, _) => value.text.isEmpty
              ? const SizedBox.shrink()
              : IconButton(
                  tooltip: 'Effacer',
                  icon: const Icon(CupertinoIcons.xmark_circle_fill),
                  onPressed: () {
                    _controller.clear();
                    ref.read(widget.filterProvider.notifier).setQuery('');
                  },
                ),
        ),
        filled: true,
        fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}

/// Puces de filtre par catégorie.
class CategoryFilterChips extends ConsumerWidget {
  const CategoryFilterChips({super.key, required this.filterProvider});

  final FilterProvider filterProvider;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(filterProvider.select((f) => f.categoryId));
    final categories = ref.watch(categoriesProvider).value ?? const [];
    final notifier = ref.read(filterProvider.notifier);

    return _HorizontalChips(
      children: [
        ChoiceChip(
          label: const Text('Toutes'),
          selected: selected == null,
          onSelected: (_) => notifier.setCategory(null),
        ),
        for (final cat in categories)
          ChoiceChip(
            avatar: Icon(CategoryIcons.of(cat.iconName), size: 16),
            label: Text(cat.name),
            selected: selected == cat.id,
            onSelected: (isSelected) =>
                notifier.setCategory(isSelected ? cat.id : null),
          ),
      ],
    );
  }
}

/// Puces de statut de l'espace public.
class PublicStatusChips extends ConsumerWidget {
  const PublicStatusChips({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected =
        ref.watch(publicCampaignFilterProvider.select((f) => f.publicStatus));
    final notifier = ref.read(publicCampaignFilterProvider.notifier);
    return _HorizontalChips(
      children: [
        for (final s in PublicStatusFilter.values)
          FilterChip(
            label: Text(s.label),
            selected: selected == s,
            showCheckmark: false,
            onSelected: (_) => notifier.setPublicStatus(s),
          ),
      ],
    );
  }
}

/// Bouton de tri (date de fin, plus récentes, proximité).
class CampaignSortButton extends ConsumerWidget {
  const CampaignSortButton({super.key, required this.filterProvider});

  final FilterProvider filterProvider;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sort = ref.watch(filterProvider.select((f) => f.sort));
    return PopupMenuButton<CampaignSort>(
      tooltip: 'Trier',
      initialValue: sort,
      onSelected: ref.read(filterProvider.notifier).setSort,
      itemBuilder: (context) => [
        for (final s in CampaignSort.values)
          CheckedPopupMenuItem(
            value: s,
            checked: s == sort,
            child: Text(s.label),
          ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(CupertinoIcons.arrow_up_arrow_down, size: 16),
            const SizedBox(width: 6),
            Text(sort.label),
          ],
        ),
      ),
    );
  }
}

class _HorizontalChips extends StatelessWidget {
  const _HorizontalChips({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: children.length,
        separatorBuilder: (_, i) => const SizedBox(width: 8),
        itemBuilder: (_, i) => Center(child: children[i]),
      ),
    );
  }
}
