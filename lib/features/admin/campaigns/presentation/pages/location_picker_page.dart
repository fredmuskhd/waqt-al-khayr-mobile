import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

/// Choix du lieu de collecte sur une carte OpenStreetMap.
/// Renvoie [latitude, longitude] via Navigator.pop, ou null si annulé.
class LocationPickerPage extends StatefulWidget {
  const LocationPickerPage({
    super.key,
    this.initialLatitude,
    this.initialLongitude,
  });

  final double? initialLatitude;
  final double? initialLongitude;

  @override
  State<LocationPickerPage> createState() => _LocationPickerPageState();
}

class _LocationPickerPageState extends State<LocationPickerPage> {
  // Casablanca par défaut.
  static const _defaultCenter = LatLng(33.5731, -7.5898);

  LatLng? _point;

  @override
  void initState() {
    super.initState();
    final lat = widget.initialLatitude;
    final lng = widget.initialLongitude;
    if (lat != null &&
        lng != null &&
        lat >= -90 &&
        lat <= 90 &&
        lng >= -180 &&
        lng <= 180) {
      _point = LatLng(lat, lng);
    }
  }

  @override
  Widget build(BuildContext context) {
    final point = _point;
    return Scaffold(
      appBar: AppBar(title: const Text('Choisir sur la carte')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: FlutterMap(
              options: MapOptions(
                initialCenter: point ?? _defaultCenter,
                initialZoom: point == null ? 11 : 15,
                onTap: (tapPosition, latLng) =>
                    setState(() => _point = latLng),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName:
                      'com.waqtalkhayr.waqt_al_khayr_mobile',
                ),
                if (point != null)
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: point,
                        width: 44,
                        height: 44,
                        alignment: Alignment.topCenter,
                        child: const Icon(
                          CupertinoIcons.location_solid,
                          color: Color(0xFFC2410C),
                          size: 44,
                        ),
                      ),
                    ],
                  ),
                ExpandableAttributionLayer(
                  expandedBuilder: (context) =>
                      const Text('© OpenStreetMap contributors'),
                ),
              ],
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    point == null
                        ? 'Touchez la carte pour placer le lieu.'
                        : '${point.latitude.toStringAsFixed(6)}, '
                            '${point.longitude.toStringAsFixed(6)}',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(100, 46),
                    ),
                    onPressed: point == null
                        ? null
                        : () => Navigator.of(context)
                            .pop([point.latitude, point.longitude]),
                    child: const Text('Valider ce lieu'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}