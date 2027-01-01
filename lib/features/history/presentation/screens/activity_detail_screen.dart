import 'dart:convert';
import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart' hide Size;
import 'package:tracker_deportivo/data/services/database_service.dart';
import 'package:tracker_deportivo/data/services/location_service.dart';
import 'package:tracker_deportivo/features/activity/presentation/providers/activity_provider.dart';
import 'package:tracker_deportivo/features/activity/presentation/screens/share_summary_screen.dart';
import 'package:tracker_deportivo/features/history/presentation/screens/edit_activity_screen.dart';

class ActivityDetailScreen extends ConsumerStatefulWidget {
  final ActivityRecord activity;

  const ActivityDetailScreen({super.key, required this.activity});

  @override
  ConsumerState<ActivityDetailScreen> createState() => _ActivityDetailScreenState();
}

class _ActivityDetailScreenState extends ConsumerState<ActivityDetailScreen> {
  List<TrackPoint> _trackPoints = [];
  List<SplitRecord> _splits = [];
  List<PersonalRecord> _records = [];
  List<BestEffort> _bestEfforts = [];
  Map<int, (int, int)> _splitIndices = {}; // km -> (startIndex, endIndex)
  BestEffort? _selectedEffort;
  int? _selectedSplitKm;
  bool _loading = true;
  MapboxMap? _mapboxMap;
  bool _is3DEnabled = true;
  PolylineAnnotationManager? _highlightManager;
  late ActivityRecord _activity;

  @override
  void initState() {
    super.initState();
    _activity = widget.activity;
    _loadData();
  }

  Future<void> _openEditScreen() async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) => EditActivityScreen(activity: _activity),
      ),
    );
    if (result == true) {
      // Reload activity data
      final db = ref.read(databaseServiceProvider);
      final activities = await db.getActivities();
      final updated = activities.firstWhere((a) => a.id == _activity.id, orElse: () => _activity);
      setState(() => _activity = updated);
    }
  }

  Future<void> _loadData() async {
    final db = ref.read(databaseServiceProvider);
    final points = await db.getTrackPoints(widget.activity.id);
    var splits = await db.getSplits(widget.activity.id);
    final records = await db.getRecordsForActivity(widget.activity.id);
    final efforts = db.calculateBestEfforts(points);
    final splitIndices = _calculateSplitIndices(points);

    // Calculate expected number of splits based on distance
    final expectedSplits = (widget.activity.distanceMeters / 1000).floor();

    // If splits are missing or incomplete, calculate from track points
    if (splits.length < expectedSplits && points.length > 10) {
      splits = _calculateSplitsFromPoints(points);
    }

    setState(() {
      _trackPoints = points;
      _splits = splits;
      _records = records;
      _bestEfforts = efforts;
      _splitIndices = splitIndices;
      _loading = false;
    });
  }

  List<SplitRecord> _calculateSplitsFromPoints(List<TrackPoint> points) {
    if (points.length < 2) return [];

    // Build cumulative distance array
    final distances = <double>[0];
    double totalDist = 0;
    for (int i = 1; i < points.length; i++) {
      totalDist += _haversineDistance(points[i - 1], points[i]);
      distances.add(totalDist);
    }

    final totalKms = (totalDist / 1000).floor();
    if (totalKms == 0) return [];

    // Calculate average pace as fallback
    final totalTime = points.last.timestamp.difference(points.first.timestamp).inSeconds;
    final avgPacePerKm = totalTime / (totalDist / 1000);

    final splits = <SplitRecord>[];

    for (int km = 1; km <= totalKms; km++) {
      final kmStart = (km - 1) * 1000.0;
      final kmEnd = km * 1000.0;

      // Find indices that bracket kmStart and kmEnd
      int startIdx = 0, endIdx = distances.length - 1;
      for (int i = 0; i < distances.length - 1; i++) {
        if (distances[i] <= kmStart && distances[i + 1] > kmStart) startIdx = i;
        if (distances[i] < kmEnd && distances[i + 1] >= kmEnd) {
          endIdx = i + 1;
          break;
        }
      }

      // Interpolate timestamps at km boundaries
      DateTime kmStartTime, kmEndTime;

      // Start time
      if (startIdx + 1 < points.length) {
        final d0 = distances[startIdx];
        final d1 = distances[startIdx + 1];
        if (d1 > d0) {
          final ratio = (kmStart - d0) / (d1 - d0);
          final ms = points[startIdx + 1].timestamp.difference(points[startIdx].timestamp).inMilliseconds;
          kmStartTime = points[startIdx].timestamp.add(Duration(milliseconds: (ms * ratio).round()));
        } else {
          kmStartTime = points[startIdx].timestamp;
        }
      } else {
        kmStartTime = points[startIdx].timestamp;
      }

      // End time
      if (endIdx > 0 && endIdx < points.length) {
        final d0 = distances[endIdx - 1];
        final d1 = distances[endIdx];
        if (d1 > d0) {
          final ratio = (kmEnd - d0) / (d1 - d0);
          final ms = points[endIdx].timestamp.difference(points[endIdx - 1].timestamp).inMilliseconds;
          kmEndTime = points[endIdx - 1].timestamp.add(Duration(milliseconds: (ms * ratio).round()));
        } else {
          kmEndTime = points[endIdx].timestamp;
        }
      } else {
        kmEndTime = points[endIdx].timestamp;
      }

      var splitSeconds = kmEndTime.difference(kmStartTime).inSeconds;

      // Only use fallback for clearly invalid data
      // 2:00/km = 30 km/h sprint, 30:00/km = 2 km/h slow hiking
      if (splitSeconds < 120 || splitSeconds > 1800) {
        splitSeconds = avgPacePerKm.round().clamp(120, 1800);
      }

      splits.add(SplitRecord(kmNumber: km, timeSeconds: splitSeconds));
    }

    return splits;
  }

  Map<int, (int, int)> _calculateSplitIndices(List<TrackPoint> points) {
    if (points.length < 2) return {};

    // Build cumulative distance array
    final distances = <double>[0];
    double totalDist = 0;
    for (int i = 1; i < points.length; i++) {
      totalDist += _haversineDistance(points[i - 1], points[i]);
      distances.add(totalDist);
    }

    final totalKms = (totalDist / 1000).floor();
    if (totalKms == 0) return {};

    final indices = <int, (int, int)>{};

    for (int km = 1; km <= totalKms; km++) {
      final kmStart = (km - 1) * 1000.0;
      final kmEnd = km * 1000.0;

      // Find first index where distance >= kmStart
      int startIdx = 0;
      for (int i = 0; i < distances.length; i++) {
        if (distances[i] >= kmStart) {
          startIdx = i;
          break;
        }
      }

      // Find first index where distance >= kmEnd
      int endIdx = distances.length - 1;
      for (int i = startIdx; i < distances.length; i++) {
        if (distances[i] >= kmEnd) {
          endIdx = i;
          break;
        }
      }

      // Ensure we have at least some range
      if (endIdx <= startIdx) {
        endIdx = (startIdx + 1).clamp(0, points.length - 1);
      }

      indices[km] = (startIdx, endIdx);
    }

    return indices;
  }

  double _haversineDistance(TrackPoint p1, TrackPoint p2) {
    const r = 6371000.0;
    final dLat = (p2.latitude - p1.latitude) * 3.141592653589793 / 180;
    final dLon = (p2.longitude - p1.longitude) * 3.141592653589793 / 180;
    final lat1 = p1.latitude * 3.141592653589793 / 180;
    final lat2 = p2.latitude * 3.141592653589793 / 180;
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2);
    return r * 2 * atan2(sqrt(a), sqrt(1 - a));
  }

  double _getDistanceAtIndex(int index) {
    if (_trackPoints.length < 2 || index <= 0) return 0;

    double distance = 0;
    final endIdx = index.clamp(0, _trackPoints.length - 1);

    for (int i = 1; i <= endIdx; i++) {
      distance += _haversineDistance(_trackPoints[i - 1], _trackPoints[i]);
    }

    return distance / 1000; // Return in km
  }

  Future<void> _selectSplit(int? km) async {
    setState(() {
      _selectedSplitKm = km;
      _selectedEffort = null; // Clear best effort selection
    });

    if (_mapboxMap == null) return;

    // Remove previous highlight
    if (_highlightManager != null) {
      await _highlightManager!.deleteAll();
    }

    if (km == null || !_splitIndices.containsKey(km)) return;

    final (startIdx, endIdx) = _splitIndices[km]!;

    _highlightManager ??= await _mapboxMap!.annotations.createPolylineAnnotationManager();

    final segmentPoints = _trackPoints.sublist(startIdx, endIdx + 1);
    final coordinates = segmentPoints.map((p) => Position(p.longitude, p.latitude)).toList();

    await _highlightManager!.create(PolylineAnnotationOptions(
      geometry: LineString(coordinates: coordinates),
      lineColor: 0xFF5A7A4A.toInt(), // Dark muted green
      lineWidth: 6.0,
    ));

    // Zoom to segment
    if (segmentPoints.isNotEmpty) {
      double minLat = segmentPoints.first.latitude;
      double maxLat = segmentPoints.first.latitude;
      double minLon = segmentPoints.first.longitude;
      double maxLon = segmentPoints.first.longitude;

      for (final p in segmentPoints) {
        if (p.latitude < minLat) minLat = p.latitude;
        if (p.latitude > maxLat) maxLat = p.latitude;
        if (p.longitude < minLon) minLon = p.longitude;
        if (p.longitude > maxLon) maxLon = p.longitude;
      }

      await _mapboxMap!.flyTo(
        CameraOptions(
          center: Point(coordinates: Position((minLon + maxLon) / 2, (minLat + maxLat) / 2)),
          zoom: 15.0,
          pitch: _is3DEnabled ? 45.0 : 0.0,
        ),
        MapAnimationOptions(duration: 500),
      );
    }
  }

  Future<void> _selectBestEffort(BestEffort? effort) async {
    setState(() {
      _selectedEffort = effort;
      _selectedSplitKm = null; // Clear split selection
    });

    if (_mapboxMap == null) return;

    // Remove previous highlight
    if (_highlightManager != null) {
      await _highlightManager!.deleteAll();
    }

    if (effort == null || _trackPoints.isEmpty) return;

    // Create highlight polyline for selected segment
    _highlightManager ??= await _mapboxMap!.annotations.createPolylineAnnotationManager();

    final segmentPoints = _trackPoints.sublist(effort.startIndex, effort.endIndex + 1);
    final coordinates = segmentPoints.map((p) => Position(p.longitude, p.latitude)).toList();

    await _highlightManager!.create(PolylineAnnotationOptions(
      geometry: LineString(coordinates: coordinates),
      lineColor: 0xFF5A7A4A.toInt(), // Dark muted green
      lineWidth: 6.0,
    ));

    // Zoom to segment
    if (segmentPoints.isNotEmpty) {
      double minLat = segmentPoints.first.latitude;
      double maxLat = segmentPoints.first.latitude;
      double minLon = segmentPoints.first.longitude;
      double maxLon = segmentPoints.first.longitude;

      for (final p in segmentPoints) {
        if (p.latitude < minLat) minLat = p.latitude;
        if (p.latitude > maxLat) maxLat = p.latitude;
        if (p.longitude < minLon) minLon = p.longitude;
        if (p.longitude > maxLon) maxLon = p.longitude;
      }

      await _mapboxMap!.flyTo(
        CameraOptions(
          center: Point(coordinates: Position((minLon + maxLon) / 2, (minLat + maxLat) / 2)),
          zoom: 15.0,
          pitch: _is3DEnabled ? 45.0 : 0.0,
        ),
        MapAnimationOptions(duration: 500),
      );
    }
  }

  void _openShareScreen() {
    if (_trackPoints.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No hay datos de ruta'), backgroundColor: Colors.red),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => ShareSummaryScreen(
          activity: widget.activity,
          trackPoints: _trackPoints,
        ),
      ),
    );
  }

  Future<void> _fitToTrack() async {
    if (_mapboxMap == null || _trackPoints.isEmpty) return;
    final bounds = _calculateBounds();
    await _mapboxMap!.flyTo(
      CameraOptions(
        center: Point(coordinates: Position(bounds['centerLon']!, bounds['centerLat']!)),
        zoom: bounds['zoom']!,
        pitch: _is3DEnabled ? 45.0 : 0.0,
        bearing: 0,
      ),
      MapAnimationOptions(duration: 500),
    );
  }

  Future<void> _zoomIn() async {
    if (_mapboxMap == null) return;
    final currentCamera = await _mapboxMap!.getCameraState();
    await _mapboxMap!.flyTo(
      CameraOptions(zoom: (currentCamera.zoom + 1).clamp(0, 20)),
      MapAnimationOptions(duration: 200),
    );
  }

  Future<void> _zoomOut() async {
    if (_mapboxMap == null) return;
    final currentCamera = await _mapboxMap!.getCameraState();
    await _mapboxMap!.flyTo(
      CameraOptions(zoom: (currentCamera.zoom - 1).clamp(0, 20)),
      MapAnimationOptions(duration: 200),
    );
  }

  Widget _buildMapButton({required IconData icon, required VoidCallback onTap, required String tooltip}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: const Color(0xFF1C1C1A).withOpacity(0.9),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0xFF3D3D36)),
        ),
        child: Icon(icon, color: const Color(0xFFE8E4DB), size: 18),
      ),
    );
  }

  void _onMapCreated(MapboxMap mapboxMap) async {
    _mapboxMap = mapboxMap;

    // Show compass for navigation control
    await mapboxMap.compass.updateSettings(CompassSettings(
      enabled: true,
      position: OrnamentPosition.TOP_RIGHT,
      marginTop: 80,
      marginRight: 10,
    ));

    // Hide other ornaments
    await mapboxMap.scaleBar.updateSettings(ScaleBarSettings(enabled: false));
    await mapboxMap.logo.updateSettings(LogoSettings(enabled: false));
    await mapboxMap.attribution.updateSettings(AttributionSettings(enabled: false));

    // Enable gestures for navigation
    await mapboxMap.gestures.updateSettings(GesturesSettings(
      scrollEnabled: true,
      rotateEnabled: true,
      pinchToZoomEnabled: true,
      doubleTapToZoomInEnabled: true,
      doubleTouchToZoomOutEnabled: true,
      pitchEnabled: true,
      quickZoomEnabled: true,
    ));

    // Wait for map style to fully load
    await Future.delayed(const Duration(milliseconds: 500));

    if (_trackPoints.isNotEmpty) {
      // Simplify track if too many points (Mapbox can struggle with >2000)
      List<TrackPoint> displayPoints = _trackPoints;
      if (_trackPoints.length > 1000) {
        final step = _trackPoints.length / 1000;
        displayPoints = [];
        for (var i = 0.0; i < _trackPoints.length; i += step) {
          displayPoints.add(_trackPoints[i.floor()]);
        }
        // Always include last point
        if (displayPoints.last != _trackPoints.last) {
          displayPoints.add(_trackPoints.last);
        }
      }

      // Add track line using GeoJSON source for better performance
      final coordinates = displayPoints.map((p) => Position(p.longitude, p.latitude)).toList();

      try {
        // Add as GeoJSON source
        await mapboxMap.style.addSource(GeoJsonSource(
          id: 'route-source',
          data: json.encode({
            'type': 'Feature',
            'geometry': {
              'type': 'LineString',
              'coordinates': coordinates.map((c) => [c.lng, c.lat]).toList(),
            },
          }),
        ));

        // Add line layer
        await mapboxMap.style.addLayer(LineLayer(
          id: 'route-layer',
          sourceId: 'route-source',
          lineColor: 0xFFD4A84B.toInt(),
          lineWidth: 4.0,
          lineCap: LineCap.ROUND,
          lineJoin: LineJoin.ROUND,
        ));
      } catch (e) {
        // Fallback to annotation manager if GeoJSON fails
        final polylineManager = await mapboxMap.annotations.createPolylineAnnotationManager();
        await polylineManager.create(PolylineAnnotationOptions(
          geometry: LineString(coordinates: coordinates),
          lineColor: 0xFFD4A84B.toInt(),
          lineWidth: 4.0,
        ));
      }

      // Add start/end markers
      final pointManager = await mapboxMap.annotations.createPointAnnotationManager();

      // Start marker (green)
      await pointManager.create(PointAnnotationOptions(
        geometry: Point(coordinates: Position(_trackPoints.first.longitude, _trackPoints.first.latitude)),
        iconSize: 1.2,
        iconColor: 0xFF8B9A6B.toInt(),
      ));

      // End marker (red) if different from start
      if (_trackPoints.length > 10) {
        await pointManager.create(PointAnnotationOptions(
          geometry: Point(coordinates: Position(_trackPoints.last.longitude, _trackPoints.last.latitude)),
          iconSize: 1.2,
          iconColor: 0xFFC9463D.toInt(),
        ));
      }

      // Fit to bounds with padding - ensure full track is visible
      final bounds = _calculateBounds();

      // Set initial camera to show full track
      await mapboxMap.setCamera(
        CameraOptions(
          center: Point(coordinates: Position(bounds['centerLon']!, bounds['centerLat']!)),
          zoom: bounds['zoom']!,
          pitch: _is3DEnabled ? 45.0 : 0.0,
          bearing: 0,
        ),
      );

      // Enable 3D terrain after camera is set
      if (_is3DEnabled) {
        await _enable3DTerrain();
      }

      // Wait a bit more for 3D terrain to load, then refit bounds
      await Future.delayed(const Duration(milliseconds: 300));

      // Refit to ensure track is fully visible after 3D loads
      await mapboxMap.setCamera(
        CameraOptions(
          center: Point(coordinates: Position(bounds['centerLon']!, bounds['centerLat']!)),
          zoom: bounds['zoom']!,
          pitch: _is3DEnabled ? 45.0 : 0.0,
          bearing: 0,
        ),
      );
    }
  }

  Future<void> _enable3DTerrain() async {
    if (_mapboxMap == null) return;

    await _mapboxMap!.style.addSource(RasterDemSource(
      id: 'mapbox-dem',
      url: 'mapbox://mapbox.mapbox-terrain-dem-v1',
      tileSize: 512,
      maxzoom: 14,
    ));

    await _mapboxMap!.style.setStyleTerrain('{"source": "mapbox-dem", "exaggeration": 1.5}');

    await _mapboxMap!.style.addLayer(SkyLayer(
      id: 'sky',
      skyType: SkyType.ATMOSPHERE,
      skyAtmosphereSun: [0.0, 90.0],
      skyAtmosphereSunIntensity: 15.0,
    ));
  }

  Map<String, double> _calculateBounds() {
    if (_trackPoints.isEmpty) return {'centerLat': -34.6037, 'centerLon': -58.3816, 'zoom': 14.0};

    double minLat = _trackPoints.first.latitude;
    double maxLat = _trackPoints.first.latitude;
    double minLon = _trackPoints.first.longitude;
    double maxLon = _trackPoints.first.longitude;

    for (final p in _trackPoints) {
      if (p.latitude < minLat) minLat = p.latitude;
      if (p.latitude > maxLat) maxLat = p.latitude;
      if (p.longitude < minLon) minLon = p.longitude;
      if (p.longitude > maxLon) maxLon = p.longitude;
    }

    // Add 15% padding to bounds
    final latPadding = (maxLat - minLat) * 0.15;
    final lonPadding = (maxLon - minLon) * 0.15;
    minLat -= latPadding;
    maxLat += latPadding;
    minLon -= lonPadding;
    maxLon += lonPadding;

    final latDiff = maxLat - minLat;
    final lonDiff = maxLon - minLon;
    final maxDiff = latDiff > lonDiff ? latDiff : lonDiff;

    // More conservative zoom levels to ensure full track is visible
    double zoom = 14.0;
    if (maxDiff >= 0.15) zoom = 10.0;
    else if (maxDiff >= 0.1) zoom = 11.0;
    else if (maxDiff >= 0.05) zoom = 12.0;
    else if (maxDiff >= 0.02) zoom = 13.0;
    else if (maxDiff >= 0.01) zoom = 13.5;
    else if (maxDiff >= 0.005) zoom = 14.0;

    return {
      'centerLat': (minLat + maxLat) / 2,
      'centerLon': (minLon + maxLon) / 2,
      'zoom': zoom,
    };
  }

  @override
  Widget build(BuildContext context) {
    final activity = _activity;

    return Scaffold(
      backgroundColor: const Color(0xFF131311),
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      width: 44, height: 44,
                      decoration: BoxDecoration(color: const Color(0xFF1C1C1A), border: Border.all(color: const Color(0xFF3D3D36)), borderRadius: BorderRadius.circular(6)),
                      child: const Icon(Icons.arrow_back, color: Color(0xFF6B6B65), size: 20),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(activity.type.toUpperCase(), style: const TextStyle(color: Color(0xFFD4A84B), fontSize: 18, fontWeight: FontWeight.w600, letterSpacing: 2)),
                      Text(_formatDate(activity.startTime), style: const TextStyle(color: Color(0xFF6B6B65), fontSize: 12)),
                    ]),
                  ),
                  GestureDetector(
                    onTap: () => setState(() => _is3DEnabled = !_is3DEnabled),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(color: _is3DEnabled ? const Color(0xFFD4A84B) : const Color(0xFF2A2A26), borderRadius: BorderRadius.circular(6)),
                      child: Text('3D', style: TextStyle(color: _is3DEnabled ? const Color(0xFF131311) : const Color(0xFFD4A84B), fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _openEditScreen,
                    child: Container(
                      width: 44, height: 44,
                      decoration: BoxDecoration(color: const Color(0xFF2A2A26), border: Border.all(color: const Color(0xFF3D3D36)), borderRadius: BorderRadius.circular(6)),
                      child: const Icon(Icons.edit, color: Color(0xFFD4A84B), size: 20),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _openShareScreen,
                    child: Container(
                      width: 44, height: 44,
                      decoration: BoxDecoration(color: const Color(0xFF8B9A6B), borderRadius: BorderRadius.circular(6)),
                      child: const Icon(Icons.share, color: Colors.white, size: 20),
                    ),
                  ),
                ],
              ),
            ),

            // Scrollable content (map + stats)
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    // 3D Map
                    Container(
                      height: 300,
                      margin: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: const Color(0xFF3D3D36))),
                      clipBehavior: Clip.antiAlias,
                      child: _loading
                          ? const Center(child: CircularProgressIndicator(color: Color(0xFFD4A84B)))
                          : _trackPoints.isEmpty
                              ? const Center(child: Text('Sin datos de track', style: TextStyle(color: Color(0xFF6B6B65))))
                              : Stack(
                                  children: [
                                    MapWidget(
                                      key: ValueKey('detail-map-$_is3DEnabled'),
                                      styleUri: 'mapbox://styles/mapbox/outdoors-v12',
                                      cameraOptions: CameraOptions(
                                        center: Point(coordinates: Position(-58.3816, -34.6037)),
                                        zoom: 14.0,
                                        pitch: _is3DEnabled ? 45.0 : 0.0,
                                      ),
                                      onMapCreated: _onMapCreated,
                                    ),
                                    // Navigation controls
                                    Positioned(
                                      right: 10,
                                      bottom: 10,
                                      child: Column(
                                        children: [
                                          // Fit to track button
                                          _buildMapButton(
                                            icon: Icons.crop_free,
                                            onTap: _fitToTrack,
                                            tooltip: 'Ver todo',
                                          ),
                                          const SizedBox(height: 6),
                                          // Zoom in
                                          _buildMapButton(
                                            icon: Icons.add,
                                            onTap: _zoomIn,
                                            tooltip: 'Acercar',
                                          ),
                                          const SizedBox(height: 6),
                                          // Zoom out
                                          _buildMapButton(
                                            icon: Icons.remove,
                                            onTap: _zoomOut,
                                            tooltip: 'Alejar',
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                    ),

                    const SizedBox(height: 16),

                    // Stats
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 16),
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(color: const Color(0xFF1C1C1A), borderRadius: BorderRadius.circular(8), border: Border.all(color: const Color(0xFF3D3D36))),
                      child: Column(children: [
                        // Perceived effort at top
                        if (activity.perceivedEffort != null) ...[
                          _buildEffortBar(activity.perceivedEffort!),
                          const SizedBox(height: 16),
                          const Divider(color: Color(0xFF3D3D36), height: 1),
                          const SizedBox(height: 16),
                        ],
                        // Records medals
                        if (_records.isNotEmpty) ...[
                          _buildRecordsMedals(),
                          const SizedBox(height: 16),
                          const Divider(color: Color(0xFF3D3D36), height: 1),
                          const SizedBox(height: 16),
                        ],
                        Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                          _buildStat('DISTANCIA', activity.formattedDistance, 'KM'),
                          Container(width: 1, height: 40, color: const Color(0xFF3D3D36)),
                          _buildStat('TIEMPO', activity.formattedDuration, ''),
                          Container(width: 1, height: 40, color: const Color(0xFF3D3D36)),
                          _buildStat('PACE', activity.formattedPace, '/KM'),
                        ]),
                        const SizedBox(height: 16),
                        Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                          if (activity.avgCadence != null) _buildMiniStat('CADENCIA', '${activity.avgCadence} spm'),
                          if (activity.maxAltitude != null) _buildMiniStat('ALT MAX', '${activity.maxAltitude!.toStringAsFixed(0)}m'),
                          if (activity.minAltitude != null) _buildMiniStat('ALT MIN', '${activity.minAltitude!.toStringAsFixed(0)}m'),
                          if (activity.maxAltitude != null && activity.minAltitude != null)
                            _buildMiniStat('DESNIVEL', '${(activity.maxAltitude! - activity.minAltitude!).toStringAsFixed(0)}m'),
                        ]),
                        // Elevation + Pace profile (Strava style)
                        if (_trackPoints.length > 1) ...[
                          const SizedBox(height: 16),
                          const Divider(color: Color(0xFF3D3D36), height: 1),
                          const SizedBox(height: 12),
                          _buildElevationPaceChart(),
                        ],
                        // Splits con barras estilo Strava
                        if (_splits.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          const Divider(color: Color(0xFF3D3D36), height: 1),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('SPLITS', style: TextStyle(fontSize: 10, color: Color(0xFF6B6B65), letterSpacing: 1)),
                              if (_selectedSplitKm != null)
                                GestureDetector(
                                  onTap: () => _selectSplit(null),
                                  child: const Text('LIMPIAR', style: TextStyle(fontSize: 10, color: Color(0xFFD4A84B), letterSpacing: 1)),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _buildSplitsBars(),
                        ],
                        // Best Efforts
                        if (_bestEfforts.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          const Divider(color: Color(0xFF3D3D36), height: 1),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('BEST EFFORTS', style: TextStyle(fontSize: 10, color: Color(0xFF6B6B65), letterSpacing: 1)),
                              if (_selectedEffort != null)
                                GestureDetector(
                                  onTap: () => _selectBestEffort(null),
                                  child: const Text('LIMPIAR', style: TextStyle(fontSize: 10, color: Color(0xFFD4A84B), letterSpacing: 1)),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _buildBestEffortsGrid(),
                        ],
                        // Additional data
                        const SizedBox(height: 16),
                        const Divider(color: Color(0xFF3D3D36), height: 1),
                        const SizedBox(height: 12),
                        const Align(alignment: Alignment.centerLeft, child: Text('DATOS', style: TextStyle(fontSize: 10, color: Color(0xFF6B6B65), letterSpacing: 1))),
                        const SizedBox(height: 12),
                        _buildDataRow('Velocidad promedio', '${((activity.avgSpeed ?? 0) * 3.6).toStringAsFixed(1)} km/h'),
                        _buildDataRow('Puntos GPS', '${activity.pointsCount}'),
                        _buildDataRow('Incluir en estadísticas', activity.includeInStats ? 'Sí' : 'No'),
                        _buildDataRow('Favorito', activity.isFavorite ? 'Sí' : 'No'),
                      ]),
                    ),

                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStat(String label, String value, String unit) {
    return Column(children: [
      Text(label, style: const TextStyle(fontSize: 9, color: Color(0xFF6B6B65), letterSpacing: 1)),
      const SizedBox(height: 4),
      Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
        Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: Color(0xFFE8E4DB), fontFamily: 'monospace')),
        if (unit.isNotEmpty) Text(' $unit', style: const TextStyle(fontSize: 10, color: Color(0xFF6B6B65))),
      ]),
    ]);
  }

  Widget _buildMiniStat(String label, String value) {
    return Column(children: [
      Text(label, style: const TextStyle(fontSize: 8, color: Color(0xFF6B6B65), letterSpacing: 1)),
      const SizedBox(height: 2),
      Text(value, style: const TextStyle(fontSize: 12, color: Color(0xFFE8E4DB), fontFamily: 'monospace', fontWeight: FontWeight.w600)),
    ]);
  }

  Widget _buildEffortBar(int effort) {
    final labels = ['Muy fácil', 'Fácil', 'Ligero', 'Moderado', 'Algo difícil', 'Difícil', 'Muy difícil', 'Intenso', 'Muy intenso', 'Máximo'];
    final color = _getEffortColor(effort);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('ESFUERZO PERCIBIDO', style: TextStyle(fontSize: 10, color: Color(0xFF6B6B65), letterSpacing: 1)),
            Text(labels[effort - 1], style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600)),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: List.generate(10, (i) {
            final e = i + 1;
            final isSelected = e <= effort;
            return Expanded(
              child: Container(
                height: 6,
                margin: EdgeInsets.only(right: i < 9 ? 3 : 0),
                decoration: BoxDecoration(
                  color: isSelected ? _getEffortColor(e) : const Color(0xFF3D3D36),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }

  Color _getEffortColor(int effort) {
    if (effort <= 3) return const Color(0xFF8B9A6B);
    if (effort <= 5) return const Color(0xFFD4A84B);
    if (effort <= 7) return const Color(0xFFE07B39);
    return const Color(0xFFC9463D);
  }

  Widget _buildDataRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF6B6B65))),
          Text(value, style: const TextStyle(fontSize: 11, color: Color(0xFFE8E4DB), fontFamily: 'monospace')),
        ],
      ),
    );
  }

  Widget _buildRecordsMedals() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.emoji_events, color: const Color(0xFFD4A84B).withOpacity(0.5), size: 12),
            const SizedBox(width: 6),
            const Text('RÉCORDS', style: TextStyle(fontSize: 9, color: Color(0xFF6B6B65), letterSpacing: 1)),
          ],
        ),
        const SizedBox(height: 6),
        ..._records.map((record) {
          final improvement = record.formattedImprovement;

          return Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Row(
              children: [
                SizedBox(
                  width: 40,
                  child: Text(
                    record.formattedDistance,
                    style: const TextStyle(
                      color: Color(0xFF6B6B65),
                      fontSize: 10,
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
                Text(
                  record.formattedTime,
                  style: const TextStyle(
                    color: Color(0xFFE8E4DB),
                    fontSize: 10,
                    fontFamily: 'monospace',
                  ),
                ),
                const SizedBox(width: 8),
                if (improvement != null)
                  Text(
                    improvement,
                    style: TextStyle(
                      color: improvement.startsWith('-')
                          ? const Color(0xFF8B9A6B)
                          : const Color(0xFFC9463D),
                      fontSize: 9,
                      fontFamily: 'monospace',
                    ),
                  )
                else
                  const Text(
                    'nuevo',
                    style: TextStyle(
                      color: Color(0xFF4A4A44),
                      fontSize: 9,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
              ],
            ),
          );
        }),
      ],
    );
  }

  String _formatDate(DateTime date) {
    final months = ['Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun', 'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic'];
    return '${date.day} ${months[date.month - 1]} ${date.year} · ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  Widget _buildBestEffortsGrid() {
    return Column(
      children: [
        // Header row
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: const [
              SizedBox(width: 70, child: Text('DIST', style: TextStyle(fontSize: 10, color: Color(0xFF6B6B65), letterSpacing: 1))),
              SizedBox(width: 70, child: Text('TIEMPO', style: TextStyle(fontSize: 10, color: Color(0xFF6B6B65), letterSpacing: 1))),
              SizedBox(width: 80, child: Text('PACE', style: TextStyle(fontSize: 10, color: Color(0xFF6B6B65), letterSpacing: 1))),
              Expanded(child: Text('ELEV', style: TextStyle(fontSize: 10, color: Color(0xFF6B6B65), letterSpacing: 1), textAlign: TextAlign.right)),
            ],
          ),
        ),
        // Data rows
        ..._bestEfforts.map((effort) {
          final isSelected = _selectedEffort == effort;

          // Calculate elevation change for this segment
          int elevChange = 0;
          if (_trackPoints.isNotEmpty && effort.endIndex < _trackPoints.length) {
            final startAlt = _trackPoints[effort.startIndex].altitude ?? 0;
            final endAlt = _trackPoints[effort.endIndex].altitude ?? 0;
            elevChange = (endAlt - startAlt).round();
          }

          return GestureDetector(
            onTap: () => _selectBestEffort(isSelected ? null : effort),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
              margin: const EdgeInsets.only(bottom: 4),
              decoration: BoxDecoration(
                color: isSelected ? const Color(0xFF5A7A4A).withOpacity(0.15) : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
                border: isSelected ? Border.all(color: const Color(0xFF5A7A4A), width: 1.5) : null,
              ),
              child: Row(
                children: [
                  // Distance
                  SizedBox(
                    width: 70,
                    child: Text(
                      effort.formattedDistance,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: isSelected ? const Color(0xFF8B9A6B) : const Color(0xFFD4A84B),
                      ),
                    ),
                  ),
                  // Time
                  SizedBox(
                    width: 70,
                    child: Text(
                      effort.formattedTime,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: isSelected ? const Color(0xFF8B9A6B) : const Color(0xFFE8E4DB),
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                  // Pace
                  SizedBox(
                    width: 80,
                    child: Text(
                      '${effort.formattedPace}/km',
                      style: TextStyle(
                        fontSize: 12,
                        color: isSelected ? const Color(0xFF8B9A6B) : const Color(0xFF8B9A6B),
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                  // Elevation
                  Expanded(
                    child: Text(
                      '${elevChange >= 0 ? '+' : ''}$elevChange m',
                      style: TextStyle(
                        fontSize: 12,
                        color: isSelected
                            ? const Color(0xFF8B9A6B)
                            : (elevChange >= 0 ? const Color(0xFF8B9A6B) : const Color(0xFFD4A84B)),
                        fontFamily: 'monospace',
                      ),
                      textAlign: TextAlign.right,
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ],
    );
  }

  Widget _buildSplitsBars() {
    if (_splits.isEmpty) return const SizedBox.shrink();

    // Calcular pace promedio y encontrar min/max para escala
    final paces = _splits.map((s) => s.timeSeconds).toList();
    final avgPace = paces.reduce((a, b) => a + b) / paces.length;
    final minPace = paces.reduce((a, b) => a < b ? a : b);
    final maxPace = paces.reduce((a, b) => a > b ? a : b);
    final range = maxPace - minPace;

    return Column(
      children: _splits.map((split) {
        // Calcular ancho relativo (más lento = más largo)
        final normalizedWidth = range > 0
            ? 0.5 + 0.5 * ((split.timeSeconds - minPace) / range)
            : 0.75;

        // Color según si es más rápido o lento que el promedio
        final isFaster = split.timeSeconds < avgPace;
        final isSelected = _selectedSplitKm == split.kmNumber;
        final barColor = isSelected
            ? const Color(0xFF5A7A4A) // Verde sutil - seleccionado
            : (isFaster
                ? const Color(0xFF8B9A6B) // Verde - más rápido
                : const Color(0xFFD4A84B)); // Amarillo - más lento

        return GestureDetector(
          onTap: () => _selectSplit(isSelected ? null : split.kmNumber),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            margin: const EdgeInsets.only(bottom: 8),
            padding: EdgeInsets.all(isSelected ? 4 : 0),
            decoration: BoxDecoration(
              border: isSelected ? Border.all(color: const Color(0xFF5A7A4A), width: 1.5) : null,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              children: [
                // Número de km
                SizedBox(
                  width: 32,
                  child: Text(
                    '${split.kmNumber}',
                    style: TextStyle(
                      fontSize: 12,
                      color: isSelected ? const Color(0xFF8B9A6B) : const Color(0xFF6B6B65),
                      fontFamily: 'monospace',
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ),
                // Barra
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      return Stack(
                        children: [
                          // Fondo
                          Container(
                            height: 24,
                            decoration: BoxDecoration(
                              color: const Color(0xFF2A2A26),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          // Barra de progreso
                          Container(
                            height: 24,
                            width: constraints.maxWidth * normalizedWidth,
                            decoration: BoxDecoration(
                              color: barColor,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                // Pace
                const SizedBox(width: 12),
                SizedBox(
                  width: 48,
                  child: Text(
                    split.formattedPace,
                    style: TextStyle(
                      fontSize: 14,
                      color: isSelected ? const Color(0xFF8B9A6B) : const Color(0xFFE8E4DB),
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.w600,
                    ),
                    textAlign: TextAlign.right,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildElevationPaceChart() {
    // Calculate total distance in km and min/max for axes
    double totalDistanceMeters = 0;
    double minElev = double.infinity, maxElev = double.negativeInfinity;
    double minPace = double.infinity, maxPace = double.negativeInfinity;

    // Calculate total distance
    for (int i = 1; i < _trackPoints.length; i++) {
      totalDistanceMeters += _haversineDistance(_trackPoints[i - 1], _trackPoints[i]);
    }
    final totalDistanceKm = totalDistanceMeters / 1000;

    // Sample points for chart
    final sampleRate = (_trackPoints.length / 80).ceil().clamp(1, 30);

    for (int i = 0; i < _trackPoints.length; i += sampleRate) {
      if (_trackPoints[i].altitude != null) {
        if (_trackPoints[i].altitude! < minElev) minElev = _trackPoints[i].altitude!;
        if (_trackPoints[i].altitude! > maxElev) maxElev = _trackPoints[i].altitude!;
      }

      if (i > 0) {
        final prevIdx = (i - sampleRate).clamp(0, _trackPoints.length - 1);
        final timeDiff = _trackPoints[i].timestamp.difference(_trackPoints[prevIdx].timestamp).inSeconds;
        final distMeters = _haversineDistance(_trackPoints[prevIdx], _trackPoints[i]);
        if (distMeters > 10) { // At least 10 meters for meaningful pace
          final paceSecPerKm = (timeDiff / distMeters) * 1000; // Convert to sec/km
          if (paceSecPerKm >= 120 && paceSecPerKm <= 1200) { // Between 2:00 and 20:00 min/km
            if (paceSecPerKm < minPace) minPace = paceSecPerKm;
            if (paceSecPerKm > maxPace) maxPace = paceSecPerKm;
          }
        }
      }
    }

    // Handle edge case where min/max are equal or invalid
    if (minPace == double.infinity) minPace = 300;
    if (maxPace == double.negativeInfinity) maxPace = 600;
    if (maxPace - minPace < 30) {
      minPace -= 30;
      maxPace += 30;
    }

    String formatPace(double secPerKm) {
      final mins = (secPerKm / 60).floor();
      final secs = (secPerKm % 60).round();
      return '$mins:${secs.toString().padLeft(2, '0')}';
    }

    // Create X axis labels in km
    final distLabels = <String>[];
    for (int i = 0; i <= 4; i++) {
      final km = (totalDistanceKm * i / 4);
      distLabels.add('${km.toStringAsFixed(1)}');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 220, // Taller chart
          child: Row(
            children: [
              // Left Y axis labels (Pace) - inverted: fast at top, slow at bottom
              SizedBox(
                width: 36,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const SizedBox(height: 4),
                    Text(formatPace(minPace), style: const TextStyle(fontSize: 8, color: Color(0xFFD4A84B), fontFamily: 'monospace')),
                    Text(formatPace((minPace + maxPace) / 2), style: const TextStyle(fontSize: 8, color: Color(0xFFD4A84B), fontFamily: 'monospace')),
                    Text(formatPace(maxPace), style: const TextStyle(fontSize: 8, color: Color(0xFFD4A84B), fontFamily: 'monospace')),
                    const SizedBox(height: 18),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              // Chart with frame
              Expanded(
                child: CustomPaint(
                  size: const Size(double.infinity, 220),
                  painter: ElevationPacePainter(
                    _trackPoints,
                    totalDistanceKm: totalDistanceKm,
                    minElev: minElev,
                    maxElev: maxElev,
                    minPace: minPace,
                    maxPace: maxPace,
                    highlightStartKm: _selectedSplitKm != null
                        ? (_selectedSplitKm! - 1).toDouble()
                        : (_selectedEffort != null ? _getDistanceAtIndex(_selectedEffort!.startIndex) : null),
                    highlightEndKm: _selectedSplitKm != null
                        ? _selectedSplitKm!.toDouble()
                        : (_selectedEffort != null ? _getDistanceAtIndex(_selectedEffort!.endIndex) : null),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              // Right Y axis labels (Elevation)
              SizedBox(
                width: 32,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 4),
                    Text('${maxElev.toStringAsFixed(0)}m', style: const TextStyle(fontSize: 8, color: Color(0xFF6B6B65), fontFamily: 'monospace')),
                    Text('${((minElev + maxElev) / 2).toStringAsFixed(0)}m', style: const TextStyle(fontSize: 8, color: Color(0xFF6B6B65), fontFamily: 'monospace')),
                    Text('${minElev.toStringAsFixed(0)}m', style: const TextStyle(fontSize: 8, color: Color(0xFF6B6B65), fontFamily: 'monospace')),
                    const SizedBox(height: 18),
                  ],
                ),
              ),
            ],
          ),
        ),
        // X axis labels with km unit
        Padding(
          padding: const EdgeInsets.only(left: 40, right: 36),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: distLabels.map((l) => Text('$l', style: const TextStyle(fontSize: 8, color: Color(0xFF6B6B65), fontFamily: 'monospace'))).toList(),
          ),
        ),
        const SizedBox(height: 4),
        const Center(child: Text('km', style: TextStyle(fontSize: 8, color: Color(0xFF6B6B65), letterSpacing: 1))),
      ],
    );
  }
}

class ElevationPacePainter extends CustomPainter {
  final List<TrackPoint> points;
  final double totalDistanceKm;
  final double minElev;
  final double maxElev;
  final double minPace;
  final double maxPace;
  final double? highlightStartKm;
  final double? highlightEndKm;

  static const elevationColor = Color(0xFF6B6B65);
  static const paceColor = Color(0xFFD4A84B);
  static const frameColor = Color(0xFF4A4A44);
  static const gridColor = Color(0xFF3A3A34);
  static const tickLength = 4.0;

  ElevationPacePainter(
    this.points, {
    this.totalDistanceKm = 0,
    this.minElev = 0,
    this.maxElev = 100,
    this.minPace = 300,
    this.maxPace = 600,
    this.highlightStartKm,
    this.highlightEndKm,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;

    const topPadding = 10.0;
    const bottomPadding = 18.0;
    final chartHeight = size.height - topPadding - bottomPadding;
    final chartWidth = size.width;

    // Draw frame (scientific style - all 4 borders)
    final framePaint = Paint()
      ..color = frameColor
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;

    canvas.drawRect(
      Rect.fromLTRB(0, topPadding, chartWidth, size.height - bottomPadding),
      framePaint,
    );

    // Draw horizontal grid lines (subtle)
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 0.5;

    for (int i = 1; i < 4; i++) {
      final y = topPadding + (chartHeight * i / 4);
      canvas.drawLine(Offset(0, y), Offset(chartWidth, y), gridPaint);
    }

    // Draw vertical grid lines
    for (int i = 1; i < 4; i++) {
      final x = chartWidth * i / 4;
      canvas.drawLine(Offset(x, topPadding), Offset(x, size.height - bottomPadding), gridPaint);
    }

    // Draw tick marks (inward)
    final tickPaint = Paint()
      ..color = frameColor
      ..strokeWidth = 1;

    for (int i = 0; i <= 4; i++) {
      final y = topPadding + (chartHeight * i / 4);
      canvas.drawLine(Offset(0, y), Offset(tickLength, y), tickPaint);
      canvas.drawLine(Offset(chartWidth, y), Offset(chartWidth - tickLength, y), tickPaint);

      final x = chartWidth * i / 4;
      canvas.drawLine(Offset(x, topPadding), Offset(x, topPadding + tickLength), tickPaint);
      canvas.drawLine(Offset(x, size.height - bottomPadding), Offset(x, size.height - bottomPadding - tickLength), tickPaint);
    }

    // Sample points for drawing - more samples for smoother curves
    final sampleRate = (points.length / 100).ceil().clamp(1, 50);
    final paces = <double>[];
    final altitudes = <double>[];

    for (int i = 0; i < points.length; i += sampleRate) {
      if (points[i].altitude != null) {
        altitudes.add(points[i].altitude!);
      }
      if (i > 0) {
        final prevIdx = (i - sampleRate).clamp(0, points.length - 1);
        final timeDiff = points[i].timestamp.difference(points[prevIdx].timestamp).inSeconds;
        final distMeters = _haversineMeters(points[prevIdx], points[i]);
        if (distMeters > 10) {
          final paceSecPerKm = (timeDiff / distMeters) * 1000;
          paces.add(paceSecPerKm.clamp(120, 1200));
        }
      }
    }

    final elevRange = (maxElev - minElev).clamp(1.0, double.infinity);
    final paceRange = (maxPace - minPace).clamp(30.0, double.infinity);

    // Draw highlight FIRST (behind everything) - using km for consistent width
    if (highlightStartKm != null && highlightEndKm != null && totalDistanceKm > 0) {
      final startX = (highlightStartKm! / totalDistanceKm) * chartWidth;
      final endX = (highlightEndKm! / totalDistanceKm) * chartWidth;

      const subtleHighlight = Color(0xFF3A4A32);
      canvas.drawRect(
        Rect.fromLTRB(startX, topPadding, endX, size.height - bottomPadding),
        Paint()..color = subtleHighlight.withOpacity(0.4)..style = PaintingStyle.fill,
      );
    }

    // Draw elevation (gray shadow)
    if (altitudes.length > 1) {
      final fillPath = ui.Path();
      fillPath.moveTo(0, size.height - bottomPadding);

      for (int i = 0; i < altitudes.length; i++) {
        final x = (i / (altitudes.length - 1)) * chartWidth;
        final normalizedElev = (altitudes[i] - minElev) / elevRange;
        final y = topPadding + chartHeight - (normalizedElev * chartHeight * 0.85);
        fillPath.lineTo(x, y.clamp(topPadding, size.height - bottomPadding));
      }

      fillPath.lineTo(chartWidth, size.height - bottomPadding);
      fillPath.close();

      canvas.drawPath(fillPath, Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [elevationColor.withOpacity(0.25), elevationColor.withOpacity(0.05)],
        ).createShader(Rect.fromLTWH(0, topPadding, chartWidth, chartHeight)));

      // Elevation line
      final elevPath = ui.Path();
      for (int i = 0; i < altitudes.length; i++) {
        final x = (i / (altitudes.length - 1)) * chartWidth;
        final normalizedElev = (altitudes[i] - minElev) / elevRange;
        final y = topPadding + chartHeight - (normalizedElev * chartHeight * 0.85);
        if (i == 0) elevPath.moveTo(x, y.clamp(topPadding, size.height - bottomPadding));
        else elevPath.lineTo(x, y.clamp(topPadding, size.height - bottomPadding));
      }

      canvas.drawPath(elevPath, Paint()
        ..color = elevationColor
        ..strokeWidth = 1.5
        ..style = PaintingStyle.stroke);
    }

    // Draw pace line - leave space at top for legend (start at 20% from top)
    if (paces.length > 1) {
      final pacePath = ui.Path();
      final paceTopMargin = chartHeight * 0.18; // Space for legend

      for (int i = 0; i < paces.length; i++) {
        final x = (i / (paces.length - 1)) * chartWidth;
        // Higher pace value (slower) = lower on chart
        final normalizedPace = (paces[i] - minPace) / paceRange;
        final y = topPadding + paceTopMargin + (normalizedPace * chartHeight * 0.70);
        if (i == 0) pacePath.moveTo(x, y.clamp(topPadding, size.height - bottomPadding));
        else pacePath.lineTo(x, y.clamp(topPadding, size.height - bottomPadding));
      }

      canvas.drawPath(pacePath, Paint()
        ..color = paceColor
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round);
    }

    // Draw legend with background (top-right)
    final legendX = chartWidth - 58;
    final legendY = topPadding + 4;

    // Legend background
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(legendX - 4, legendY - 2, 60, 28),
        const Radius.circular(4),
      ),
      Paint()..color = const Color(0xFF1C1C1A).withOpacity(0.85),
    );

    canvas.drawLine(
      Offset(legendX, legendY + 6),
      Offset(legendX + 12, legendY + 6),
      Paint()..color = paceColor..strokeWidth = 2,
    );
    _drawText(canvas, 'PACE', legendX + 16, legendY + 2, paceColor, 8);

    canvas.drawLine(
      Offset(legendX, legendY + 18),
      Offset(legendX + 12, legendY + 18),
      Paint()..color = elevationColor..strokeWidth = 2,
    );
    _drawText(canvas, 'ELEV', legendX + 16, legendY + 14, elevationColor, 8);
  }

  void _drawText(Canvas canvas, String text, double x, double y, Color color, double fontSize) {
    final textPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontFamily: 'monospace',
          letterSpacing: 0.5,
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();
    textPainter.paint(canvas, Offset(x, y));
  }

  double _haversineMeters(TrackPoint p1, TrackPoint p2) {
    const r = 6371000.0; // Earth radius in meters
    final dLat = (p2.latitude - p1.latitude) * pi / 180;
    final dLon = (p2.longitude - p1.longitude) * pi / 180;
    final lat1 = p1.latitude * pi / 180;
    final lat2 = p2.latitude * pi / 180;
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2);
    return r * 2 * atan2(sqrt(a), sqrt(1 - a));
  }

  @override
  bool shouldRepaint(covariant ElevationPacePainter oldDelegate) {
    return oldDelegate.highlightStartKm != highlightStartKm ||
           oldDelegate.highlightEndKm != highlightEndKm ||
           oldDelegate.minPace != minPace ||
           oldDelegate.maxPace != maxPace;
  }
}
