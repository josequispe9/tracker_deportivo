import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart' hide Size;
import 'package:tracker_deportivo/data/services/database_service.dart';
import 'package:tracker_deportivo/data/services/location_service.dart';
import 'package:tracker_deportivo/features/activity/presentation/providers/activity_provider.dart';
import 'package:tracker_deportivo/features/activity/presentation/screens/share_summary_screen.dart';

class ActivityDetailScreen extends ConsumerStatefulWidget {
  final ActivityRecord activity;

  const ActivityDetailScreen({super.key, required this.activity});

  @override
  ConsumerState<ActivityDetailScreen> createState() => _ActivityDetailScreenState();
}

class _ActivityDetailScreenState extends ConsumerState<ActivityDetailScreen> {
  List<TrackPoint> _trackPoints = [];
  List<SplitRecord> _splits = [];
  bool _loading = true;
  MapboxMap? _mapboxMap;
  bool _is3DEnabled = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final db = ref.read(databaseServiceProvider);
    final points = await db.getTrackPoints(widget.activity.id);
    final splits = await db.getSplits(widget.activity.id);
    setState(() {
      _trackPoints = points;
      _splits = splits;
      _loading = false;
    });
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

  void _onMapCreated(MapboxMap mapboxMap) async {
    _mapboxMap = mapboxMap;

    if (_trackPoints.isNotEmpty) {
      // Add track line
      final polylineManager = await mapboxMap.annotations.createPolylineAnnotationManager();
      final coordinates = _trackPoints.map((p) => Position(p.longitude, p.latitude)).toList();

      await polylineManager.create(PolylineAnnotationOptions(
        geometry: LineString(coordinates: coordinates),
        lineColor: 0xFFD4A84B.toInt(),
        lineWidth: 4.0,
      ));

      // Add markers
      final pointManager = await mapboxMap.annotations.createPointAnnotationManager();

      // Start marker
      await pointManager.create(PointAnnotationOptions(
        geometry: Point(coordinates: Position(_trackPoints.first.longitude, _trackPoints.first.latitude)),
        iconSize: 1.5,
        iconColor: 0xFF8B9A6B.toInt(),
      ));

      // Fit to bounds
      final bounds = _calculateBounds();
      await mapboxMap.flyTo(
        CameraOptions(
          center: Point(coordinates: Position(bounds['centerLon']!, bounds['centerLat']!)),
          zoom: bounds['zoom']!,
          pitch: _is3DEnabled ? 45.0 : 0.0,
        ),
        MapAnimationOptions(duration: 1000),
      );

      // Enable 3D terrain
      if (_is3DEnabled) {
        await _enable3DTerrain();
      }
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
    if (_trackPoints.isEmpty) return {'centerLat': -34.6037, 'centerLon': -58.3816, 'zoom': 15.0};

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

    final latDiff = maxLat - minLat;
    final lonDiff = maxLon - minLon;
    final maxDiff = latDiff > lonDiff ? latDiff : lonDiff;

    double zoom = 16.0;
    if (maxDiff >= 0.1) zoom = 11.0;
    else if (maxDiff >= 0.05) zoom = 13.0;
    else if (maxDiff >= 0.01) zoom = 14.0;
    else if (maxDiff >= 0.005) zoom = 15.0;

    return {
      'centerLat': (minLat + maxLat) / 2,
      'centerLon': (minLon + maxLon) / 2,
      'zoom': zoom,
    };
  }

  @override
  Widget build(BuildContext context) {
    final activity = widget.activity;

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

            // 3D Map
            Expanded(
              flex: 2,
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: const Color(0xFF3D3D36))),
                clipBehavior: Clip.antiAlias,
                child: _loading
                    ? const Center(child: CircularProgressIndicator(color: Color(0xFFD4A84B)))
                    : _trackPoints.isEmpty
                        ? const Center(child: Text('Sin datos de track', style: TextStyle(color: Color(0xFF6B6B65))))
                        : MapWidget(
                            key: ValueKey('detail-map-$_is3DEnabled'),
                            styleUri: 'mapbox://styles/mapbox/outdoors-v12',
                            cameraOptions: CameraOptions(
                              center: Point(coordinates: Position(-58.3816, -34.6037)),
                              zoom: 14.0,
                              pitch: _is3DEnabled ? 45.0 : 0.0,
                            ),
                            onMapCreated: _onMapCreated,
                          ),
              ),
            ),

            const SizedBox(height: 16),

            // Stats
            Expanded(
              flex: 1,
              child: SingleChildScrollView(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(color: const Color(0xFF1C1C1A), borderRadius: BorderRadius.circular(8), border: Border.all(color: const Color(0xFF3D3D36))),
                  child: Column(children: [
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
                    // Elevation profile
                    if (_trackPoints.isNotEmpty && _trackPoints.any((p) => p.altitude != null)) ...[
                      const SizedBox(height: 16),
                      const Divider(color: Color(0xFF3D3D36), height: 1),
                      const SizedBox(height: 12),
                      const Align(alignment: Alignment.centerLeft, child: Text('ELEVACION', style: TextStyle(fontSize: 10, color: Color(0xFF6B6B65), letterSpacing: 1))),
                      const SizedBox(height: 8),
                      SizedBox(height: 60, child: CustomPaint(size: const Size(double.infinity, 60), painter: ElevationPainter(_trackPoints))),
                    ],
                    // Splits con barras estilo Strava
                    if (_splits.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      const Divider(color: Color(0xFF3D3D36), height: 1),
                      const SizedBox(height: 12),
                      const Align(alignment: Alignment.centerLeft, child: Text('SPLITS', style: TextStyle(fontSize: 10, color: Color(0xFF6B6B65), letterSpacing: 1))),
                      const SizedBox(height: 12),
                      _buildSplitsBars(),
                    ],
                  ]),
                ),
              ),
            ),

            const SizedBox(height: 16),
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

  String _formatDate(DateTime date) {
    final months = ['Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun', 'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic'];
    return '${date.day} ${months[date.month - 1]} ${date.year} · ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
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
        final barColor = isFaster
            ? const Color(0xFF8B9A6B) // Verde - más rápido
            : const Color(0xFFD4A84B); // Amarillo - más lento

        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              // Número de km
              SizedBox(
                width: 32,
                child: Text(
                  '${split.kmNumber}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF6B6B65),
                    fontFamily: 'monospace',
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
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFFE8E4DB),
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w600,
                  ),
                  textAlign: TextAlign.right,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class ElevationPainter extends CustomPainter {
  final List<TrackPoint> points;

  ElevationPainter(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    final altitudes = points.where((p) => p.altitude != null).map((p) => p.altitude!).toList();
    if (altitudes.length < 2) return;

    final minAlt = altitudes.reduce((a, b) => a < b ? a : b);
    final maxAlt = altitudes.reduce((a, b) => a > b ? a : b);
    final range = maxAlt - minAlt;
    if (range < 1) return;

    final path = ui.Path();
    final fillPath = ui.Path();

    for (int i = 0; i < altitudes.length; i++) {
      final x = (i / (altitudes.length - 1)) * size.width;
      final y = size.height - ((altitudes[i] - minAlt) / range) * size.height;

      if (i == 0) {
        path.moveTo(x, y);
        fillPath.moveTo(x, size.height);
        fillPath.lineTo(x, y);
      } else {
        path.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
    }

    fillPath.lineTo(size.width, size.height);
    fillPath.close();

    final fillPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0x408B9A6B), Color(0x008B9A6B)],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(fillPath, fillPaint);

    final linePaint = Paint()
      ..color = const Color(0xFF8B9A6B)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, linePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
