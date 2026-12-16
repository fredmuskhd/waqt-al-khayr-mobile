import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../auth/data/auth_providers.dart';
import '../../auth/domain/user_profile.dart';
import '../../locations/domain/location.dart';
import '../data/map_repository.dart';
import '../domain/map_point.dart';

class MapPage extends ConsumerStatefulWidget {
  const MapPage({this.campaignId, super.key});

  final String? campaignId;

  @override
  ConsumerState<MapPage> createState() => _MapPageState();
}

class _MapPageState extends ConsumerState<MapPage> {
  final MapController _mapController = MapController();
  LocationType? _filter;
  MapPoint? _selected;
  LatLng? _userPosition;
  bool _locating = false;

  @override
  void didUpdateWidget(covariant MapPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.campaignId != widget.campaignId) {
      _filter = null;
      _selected = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final points = widget.campaignId == null
        ? ref.watch(mapPointsProvider)
        : ref.watch(mapPointsForCampaignProvider(widget.campaignId!));
    final campaignPoints = ref.watch(
      campaignMapPointsProvider(widget.campaignId),
    );
    final pointsProvider = widget.campaignId == null
        ? mapPointsProvider
        : mapPointsForCampaignProvider(widget.campaignId!);
    final session = ref.watch(authSessionProvider).asData?.value;
    final isAdmin =
        session?.profile?.roles.contains(UserRole.admin) == true &&
        session?.hasAdminClaim == true;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Carte solidaire'),
        actions: [
          if (isAdmin)
            IconButton(
              tooltip: 'Gérer les lieux',
              onPressed: () => context.push('/admin/locations'),
              icon: const Icon(CupertinoIcons.pencil_ellipsis_rectangle),
            ),
          IconButton(
            tooltip: 'Me localiser',
            onPressed: _locating ? null : _locateMe,
            icon: _locating
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(CupertinoIcons.location),
          ),
        ],
      ),
      body: points.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  CupertinoIcons.map,
                  color: AppColors.muted,
                  size: 38,
                ),
                const SizedBox(height: AppSpacing.md),
                const Text(
                  'La carte ne peut pas charger les lieux.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.sm),
                TextButton(
                  onPressed: () => ref.invalidate(pointsProvider),
                  child: const Text('Réessayer'),
                ),
              ],
            ),
          ),
        ),
        data: (allPoints) {
          final allMapPoints = [
            ...allPoints,
            ...campaignPoints.asData?.value ?? const <MapPoint>[],
          ];
          final visiblePoints = allMapPoints
              .where((point) => _filter == null || point.type == _filter)
              .toList(growable: false);
          final focusedPoint = widget.campaignId == null
              ? null
              : allMapPoints
                    .where((point) => point.id == 'campaign-${widget.campaignId}')
                    .firstOrNull;
          return Column(
            children: [
              _MapFilters(
                selected: _filter,
                onSelected: (filter) => setState(() {
                  _filter = filter;
                  if (_selected != null && _selected!.type != filter) {
                    _selected = null;
                  }
                }),
              ),
              Expanded(
                child: Stack(
                  children: [
                    FlutterMap(
                      mapController: _mapController,
                      options: MapOptions(
                        initialCenter: focusedPoint == null
                            ? const LatLng(33.5731, -7.5898)
                            : LatLng(
                                focusedPoint.latitude,
                                focusedPoint.longitude,
                              ),
                        initialZoom: focusedPoint == null ? 5 : 13,
                        minZoom: 2,
                        maxZoom: 18,
                      ),
                      children: [
                        TileLayer(
                          urlTemplate:
                              'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName:
                              'com.waqtalkhayr.waqt_al_khayr_mobile',
                          maxNativeZoom: 19,
                        ),
                        MarkerLayer(
                          markers: [
                            for (final point in visiblePoints)
                              Marker(
                                point: LatLng(point.latitude, point.longitude),
                                width: 48,
                                height: 54,
                                child: GestureDetector(
                                  onTap: () {
                                    setState(() => _selected = point);
                                    _mapController.move(
                                      LatLng(point.latitude, point.longitude),
                                      13,
                                    );
                                  },
                                  child: _MapMarker(
                                    type: point.type,
                                    selected: _selected?.id == point.id,
                                  ),
                                ),
                              ),
                            if (_userPosition != null)
                              Marker(
                                point: _userPosition!,
                                width: 22,
                                height: 22,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: Colors.blue,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 4,
                                    ),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Color(0x33000000),
                                        blurRadius: 8,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                    Positioned(
                      top: AppSpacing.md,
                      right: AppSpacing.md,
                      child: _MapAttribution(),
                    ),
                    if (visiblePoints.isEmpty)
                      Positioned(
                        left: AppSpacing.md,
                        right: AppSpacing.md,
                        top: AppSpacing.md,
                        child: _MapNotice(
                          text: campaignPoints.hasError
                              ? 'Les campagnes n’ont pas pu être chargées : ${campaignPoints.error}'
                              : allMapPoints.isEmpty
                              ? widget.campaignId == null
                                    ? 'Aucun point à afficher pour le moment. Publiez une campagne avec des coordonnées ou ajoutez un lieu de collecte.'
                                    : 'Aucun lieu actif n’est associé à cette campagne.'
                              : 'Aucun lieu dans cette catégorie.',
                        ),
                      ),
                    if (campaignPoints.hasError && visiblePoints.isNotEmpty)
                      Positioned(
                        left: AppSpacing.md,
                        right: AppSpacing.md,
                        top: AppSpacing.md,
                        child: _MapNotice(
                          text:
                              'Les campagnes ne peuvent pas être chargées : ${campaignPoints.error}',
                        ),
                      ),
                    if (campaignPoints.isLoading && allMapPoints.isEmpty)
                      const Positioned(
                        left: AppSpacing.md,
                        right: AppSpacing.md,
                        top: AppSpacing.md,
                        child: _MapNotice(
                          text: 'Chargement des campagnes et des lieux…',
                        ),
                      ),
                    if (_selected != null)
                      Positioned(
                        left: AppSpacing.md,
                        right: AppSpacing.md,
                        bottom: AppSpacing.md,
                        child: _SelectedLocationCard(
                          point: _selected!,
                          distanceKm: _userPosition == null
                              ? null
                              : _selected!.distanceKilometersFrom(
                                  _userPosition!.latitude,
                                  _userPosition!.longitude,
                                ),
                          onClose: () => setState(() => _selected = null),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  AppSpacing.md,
                ),
                child: Row(
                  children: [
                    const Icon(
                      CupertinoIcons.info_circle,
                      color: AppColors.muted,
                      size: 17,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        '${visiblePoints.length} lieu${visiblePoints.length == 1 ? '' : 'x'} affiché${visiblePoints.length == 1 ? '' : 's'}',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () =>
                          context.push(isAdmin ? '/admin/posts' : '/posts'),
                      icon: const Icon(CupertinoIcons.news),
                      label: const Text('Actualités'),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _locateMe() async {
    setState(() => _locating = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _showMessage('Activez la localisation de votre appareil.');
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _showMessage('L’accès à votre position n’a pas été autorisé.');
        return;
      }

      final position = await Geolocator.getCurrentPosition();
      final point = LatLng(position.latitude, position.longitude);
      if (!mounted) return;
      setState(() => _userPosition = point);
      _mapController.move(point, 13);
    } on LocationServiceDisabledException {
      _showMessage('Activez la localisation de votre appareil.');
    } on PermissionDeniedException {
      _showMessage('L’accès à votre position n’a pas été autorisé.');
    } on PlatformException {
      _showMessage('Votre position est momentanément indisponible.');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }
}

class _MapFilters extends StatelessWidget {
  const _MapFilters({required this.selected, required this.onSelected});

  final LocationType? selected;
  final ValueChanged<LocationType?> onSelected;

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
          _FilterChip(
            label: 'Tous',
            selected: selected == null,
            onTap: () => onSelected(null),
          ),
          for (final type in LocationType.values) ...[
            const SizedBox(width: AppSpacing.sm),
            _FilterChip(
              label: type.label,
              selected: selected == type,
              onTap: () => onSelected(type),
            ),
          ],
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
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
      labelStyle: TextStyle(
        color: selected ? Colors.white : AppColors.ink,
        fontWeight: FontWeight.w600,
      ),
      backgroundColor: Colors.white,
      side: BorderSide(color: selected ? AppColors.forest : AppColors.line),
    );
  }
}

class _MapMarker extends StatelessWidget {
  const _MapMarker({required this.type, required this.selected});

  final LocationType type;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final color = switch (type) {
      LocationType.collection => AppColors.forest,
      LocationType.distribution => AppColors.gold,
      LocationType.association => const Color(0xFF5469A8),
    };
    final icon = switch (type) {
      LocationType.collection => CupertinoIcons.cube_box_fill,
      LocationType.distribution => CupertinoIcons.heart_fill,
      LocationType.association => CupertinoIcons.building_2_fill,
    };
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: selected ? 4 : 3),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Icon(icon, color: Colors.white, size: selected ? 22 : 19),
    );
  }
}

class _MapAttribution extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(AppRadii.sm),
      ),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        child: Text('© OpenStreetMap', style: TextStyle(fontSize: 10)),
      ),
    );
  }
}

class _MapNotice extends StatelessWidget {
  const _MapNotice({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.96),
      borderRadius: BorderRadius.circular(AppRadii.md),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            const Icon(CupertinoIcons.map_pin_ellipse, color: AppColors.forest),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: Text(text)),
          ],
        ),
      ),
    );
  }
}

class _SelectedLocationCard extends StatelessWidget {
  const _SelectedLocationCard({
    required this.point,
    required this.distanceKm,
    required this.onClose,
  });

  final MapPoint point;
  final double? distanceKm;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            _MapMarker(type: point.type, selected: false),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    point.name,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    point.address,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  if (distanceKm != null) ...[
                    const SizedBox(height: 3),
                    Text(
                      distanceKm! < 1
                          ? '${(distanceKm! * 1000).round()} m à vol d’oiseau'
                          : '${distanceKm!.toStringAsFixed(1)} km à vol d’oiseau',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                  if (point.openingHours.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      'Horaires : ${point.openingHours.entries.map((entry) => '${entry.key} ${entry.value}').join(' · ')}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                  if (point.description.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      point.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Itinéraire',
                  onPressed: () => _openDirections(context),
                  icon: const Icon(CupertinoIcons.location_north_fill),
                ),
                IconButton(
                  tooltip: 'Fermer',
                  onPressed: onClose,
                  icon: const Icon(CupertinoIcons.xmark),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openDirections(BuildContext context) async {
    final uri = Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': '${point.latitude},${point.longitude}',
      'travelmode': 'driving',
    });
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Aucune application de navigation disponible.'),
          ),
        );
      }
    } on PlatformException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Itinéraire impossible : ${error.message}')),
        );
      }
    }
  }
}
