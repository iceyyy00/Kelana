import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../models/place.dart';
import '../models/itinerary.dart';
import '../core/constants/app_colors.dart';

class MapViewWidget extends StatefulWidget {
  final List<Place> places;
  final List<LatLngPoint> polylinePoints;
  final String routeStatus;
  final Function(Place)? onMarkerTapped;

  const MapViewWidget({
    super.key,
    required this.places,
    this.polylinePoints = const [],
    this.routeStatus = 'unavailable',
    this.onMarkerTapped,
  });

  @override
  State<MapViewWidget> createState() => _MapViewWidgetState();
}

class _MapViewWidgetState extends State<MapViewWidget> {
  final MapController _mapController = MapController();
  int? _selectedPlaceIndex;
  int _tileLayerKey = 0;
  bool _hasTileError = false;

  List<LatLng> get _placePoints => widget.places
      .where((place) => _isValidCoordinate(place.lat, place.lng))
      .map((place) => LatLng(place.lat, place.lng))
      .toList();

  List<LatLng> get _routePoints => widget.polylinePoints
      .where((point) => _isValidCoordinate(point.lat, point.lng))
      .map((point) => LatLng(point.lat, point.lng))
      .toList();

  List<LatLng> get _allMapPoints => [
        ..._placePoints,
        if (_routePoints.length > 1) ..._routePoints,
      ];

  bool get _hasDistinctMapPoints {
    if (_allMapPoints.length < 2) return false;
    final first = _allMapPoints.first;
    return _allMapPoints.skip(1).any(
          (point) =>
              point.latitude != first.latitude ||
              point.longitude != first.longitude,
        );
  }

  LatLng get _initialCenter =>
      _allMapPoints.isEmpty ? const LatLng(-2.5, 118) : _allMapPoints.first;

  CameraFit? get _initialCameraFit => _hasDistinctMapPoints
      ? CameraFit.bounds(
          bounds: LatLngBounds.fromPoints(_allMapPoints),
          padding: const EdgeInsets.all(48),
        )
      : null;

  bool get _hasRoadRoute =>
      widget.routeStatus == 'road' && _routePoints.length > 1;

  bool get _hasEstimatedRoute =>
      widget.routeStatus == 'estimated' && _routePoints.length > 1;

  @override
  void didUpdateWidget(covariant MapViewWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_coordinatesChanged(oldWidget.places, widget.places) ||
        _coordinatesChanged(oldWidget.polylinePoints, widget.polylinePoints)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _hasDistinctMapPoints) {
          _mapController.fitCamera(
            CameraFit.bounds(
              bounds: LatLngBounds.fromPoints(_allMapPoints),
              padding: const EdgeInsets.all(48),
            ),
          );
        }
      });
    }

    if (_selectedPlaceIndex != null &&
        _selectedPlaceIndex! >= widget.places.length) {
      _selectedPlaceIndex = null;
    }
  }

  bool _coordinatesChanged<T>(List<T> oldItems, List<T> newItems) {
    if (oldItems.length != newItems.length) return true;
    for (var index = 0; index < oldItems.length; index++) {
      final oldItem = oldItems[index];
      final newItem = newItems[index];
      if (oldItem is Place && newItem is Place) {
        if (oldItem.lat != newItem.lat || oldItem.lng != newItem.lng) {
          return true;
        }
      } else if (oldItem is LatLngPoint && newItem is LatLngPoint) {
        if (oldItem.lat != newItem.lat || oldItem.lng != newItem.lng) {
          return true;
        }
      }
    }
    return false;
  }

  bool _isValidCoordinate(double lat, double lng) =>
      lat.isFinite &&
      lng.isFinite &&
      lat >= -90 &&
      lat <= 90 &&
      lng >= -180 &&
      lng <= 180 &&
      !(lat == 0 && lng == 0);

  String get _routeLabel => switch (widget.routeStatus) {
        'road' => 'Rute jalan OSRM',
        'estimated' => 'Garis estimasi',
        _ => 'Rute belum tersedia',
      };

  void _retryTiles() {
    setState(() {
      _hasTileError = false;
      _tileLayerKey++;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.places.isEmpty) {
      return Container(
        height: 240,
        margin: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.darkSurface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Center(
          child: Text(
            'Peta rute perjalanan akan muncul di sini',
            style: TextStyle(color: AppColors.darkTextSecondary),
          ),
        ),
      );
    }

    return Container(
      height: 260,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.darkSurface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: _initialCenter,
                initialZoom: _hasDistinctMapPoints ? 12 : 14,
                initialCameraFit: _initialCameraFit,
              ),
              children: [
                TileLayer(
                  key: ValueKey(_tileLayerKey),
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.kelana_app',
                  errorTileCallback: (_, __, ___) {
                    if (mounted && !_hasTileError) {
                      setState(() => _hasTileError = true);
                    }
                  },
                ),
                if (_hasRoadRoute || _hasEstimatedRoute)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: _routePoints,
                        color: _hasRoadRoute
                            ? AppColors.primary
                            : AppColors.secondary,
                        strokeWidth: 4,
                      ),
                    ],
                  ),
                MarkerLayer(
                  markers: [
                    for (final entry in widget.places.asMap().entries)
                      if (_isValidCoordinate(entry.value.lat, entry.value.lng))
                        Marker(
                          point: LatLng(entry.value.lat, entry.value.lng),
                          width: 48,
                          height: 54,
                          alignment: Alignment.bottomCenter,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              setState(() => _selectedPlaceIndex = entry.key);
                              widget.onMarkerTapped?.call(entry.value);
                            },
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: _selectedPlaceIndex == entry.key
                                        ? AppColors.secondary
                                        : (entry.value.visited
                                            ? AppColors.success
                                            : AppColors.primary),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 2,
                                    ),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Colors.black45,
                                        blurRadius: 6,
                                        offset: Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Text(
                                    '${entry.key + 1}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.arrow_drop_down,
                                  color: _selectedPlaceIndex == entry.key
                                      ? AppColors.secondary
                                      : AppColors.primary,
                                  size: 16,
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
              top: 12,
              left: 12,
              right: 12,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.68),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.map_outlined,
                      color: AppColors.primaryLight,
                      size: 14,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${widget.places.length} titik kunjungan · $_routeLabel',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_hasTileError)
              Positioned(
                top: 48,
                left: 12,
                right: 12,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.78),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Tile peta gagal dimuat. Periksa koneksi internet.',
                          style: TextStyle(color: Colors.white, fontSize: 11),
                        ),
                      ),
                      TextButton(
                        onPressed: _retryTiles,
                        child: const Text('Coba lagi'),
                      ),
                    ],
                  ),
                ),
              ),
            if (_selectedPlaceIndex != null &&
                _selectedPlaceIndex! < widget.places.length)
              Positioned(
                bottom: 30,
                left: 12,
                right: 12,
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black26,
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 12,
                        backgroundColor: AppColors.primary,
                        child: Text(
                          '${_selectedPlaceIndex! + 1}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              widget.places[_selectedPlaceIndex!].name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              widget.places[_selectedPlaceIndex!].category,
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.close,
                          size: 16,
                          color: AppColors.textSecondary,
                        ),
                        onPressed: () =>
                            setState(() => _selectedPlaceIndex = null),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  ),
                ),
              ),
            const Positioned(
              bottom: 5,
              left: 8,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.all(Radius.circular(4)),
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  child: Text(
                    '© OpenStreetMap contributors',
                    style: TextStyle(fontSize: 9, color: Colors.black87),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
