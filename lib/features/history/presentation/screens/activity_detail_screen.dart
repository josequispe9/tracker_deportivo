import 'dart:math';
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
  List<PersonalRecord> _records = [];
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
    final records = await db.getRecordsForActivity(widget.activity.id);
    setState(() {
      _trackPoints = points;
      _splits = splits;
      _records = records;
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

    // Hide map ornaments
    await mapboxMap.scaleBar.updateSettings(ScaleBarSettings(enabled: false));
    await mapboxMap.logo.updateSettings(LogoSettings(enabled: false));
    await mapboxMap.attribution.updateSettings(AttributionSettings(enabled: false));

    // Wait for map style to fully load before enabling 3D
    await Future.delayed(const Duration(milliseconds: 500));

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
                          Row(
                            children: [
                              Container(width: 8, height: 3, decoration: BoxDecoration(color: const Color(0xFF8B9A6B), borderRadius: BorderRadius.circular(2))),
                              const SizedBox(width: 6),
                              const Text('ELEVACIÓN', style: TextStyle(fontSize: 9, color: Color(0xFF6B6B65), letterSpacing: 1)),
                              const SizedBox(width: 16),
                              Container(width: 8, height: 3, decoration: BoxDecoration(color: const Color(0xFFD4A84B), borderRadius: BorderRadius.circular(2))),
                              const SizedBox(width: 6),
                              const Text('PACE', style: TextStyle(fontSize: 9, color: Color(0xFF6B6B65), letterSpacing: 1)),
                            ],
                          ),
                          const SizedBox(height: 8),
                          SizedBox(height: 100, child: CustomPaint(size: const Size(double.infinity, 100), painter: ElevationPacePainter(_trackPoints))),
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
          children: const [
            Icon(Icons.emoji_events, color: Color(0xFFFFD700), size: 18),
            SizedBox(width: 8),
            Text('RÉCORDS EN ESTA ACTIVIDAD', style: TextStyle(fontSize: 10, color: Color(0xFFD4A84B), letterSpacing: 1, fontWeight: FontWeight.w600)),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _records.map((record) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFFFD700), Color(0xFFDAA520)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFFFD700).withOpacity(0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.star, color: Colors.white, size: 14),
                  const SizedBox(width: 6),
                  Text(
                    '${record.formattedDistance} - ${record.formattedTime}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ],
    );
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

class ElevationPacePainter extends CustomPainter {
  final List<TrackPoint> points;
  static const elevationColor = Color(0xFF8B9A6B);
  static const paceColor = Color(0xFFD4A84B);

  ElevationPacePainter(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;

    // Calculate pace for each segment (sample every N points for smoothing)
    final sampleRate = (points.length / 50).ceil().clamp(1, 20);
    final paces = <double>[];
    final altitudes = <double>[];

    for (int i = 0; i < points.length; i += sampleRate) {
      // Altitude
      if (points[i].altitude != null) {
        altitudes.add(points[i].altitude!);
      }

      // Pace (time per distance)
      if (i > 0) {
        final prevIdx = (i - sampleRate).clamp(0, points.length - 1);
        final timeDiff = points[i].timestamp.difference(points[prevIdx].timestamp).inSeconds;
        final dist = _haversine(points[prevIdx], points[i]);
        if (dist > 0.001) { // At least 1 meter
          final pace = timeDiff / dist; // seconds per km
          paces.add(pace.clamp(120, 1200)); // Clamp between 2:00 and 20:00 min/km
        }
      }
    }

    // Draw elevation (bottom layer, filled)
    if (altitudes.length > 1) {
      final minAlt = altitudes.reduce((a, b) => a < b ? a : b);
      final maxAlt = altitudes.reduce((a, b) => a > b ? a : b);
      final altRange = maxAlt - minAlt;

      if (altRange >= 1) {
        final fillPath = ui.Path();
        fillPath.moveTo(0, size.height);

        for (int i = 0; i < altitudes.length; i++) {
          final x = (i / (altitudes.length - 1)) * size.width;
          final y = size.height - ((altitudes[i] - minAlt) / altRange) * size.height * 0.8;
          fillPath.lineTo(x, y);
        }

        fillPath.lineTo(size.width, size.height);
        fillPath.close();

        final fillPaint = Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x308B9A6B), Color(0x058B9A6B)],
          ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
        canvas.drawPath(fillPath, fillPaint);

        // Elevation line
        final elevPath = ui.Path();
        for (int i = 0; i < altitudes.length; i++) {
          final x = (i / (altitudes.length - 1)) * size.width;
          final y = size.height - ((altitudes[i] - minAlt) / altRange) * size.height * 0.8;
          if (i == 0) elevPath.moveTo(x, y);
          else elevPath.lineTo(x, y);
        }

        canvas.drawPath(elevPath, Paint()
          ..color = elevationColor
          ..strokeWidth = 1.5
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round);
      }
    }

    // Draw pace line (top layer)
    if (paces.length > 1) {
      final minPace = paces.reduce((a, b) => a < b ? a : b);
      final maxPace = paces.reduce((a, b) => a > b ? a : b);
      final paceRange = maxPace - minPace;

      if (paceRange > 0) {
        final pacePath = ui.Path();

        for (int i = 0; i < paces.length; i++) {
          final x = (i / (paces.length - 1)) * size.width;
          // Invert pace (lower pace = faster = higher on chart)
          final y = size.height * 0.1 + ((paces[i] - minPace) / paceRange) * size.height * 0.7;
          if (i == 0) pacePath.moveTo(x, y);
          else pacePath.lineTo(x, y);
        }

        canvas.drawPath(pacePath, Paint()
          ..color = paceColor
          ..strokeWidth = 2
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round);
      }
    }
  }

  double _haversine(TrackPoint p1, TrackPoint p2) {
    const r = 6371.0; // Earth radius in km
    final dLat = _toRad(p2.latitude - p1.latitude);
    final dLon = _toRad(p2.longitude - p1.longitude);
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_toRad(p1.latitude)) * cos(_toRad(p2.latitude)) * sin(dLon / 2) * sin(dLon / 2);
    return r * 2 * atan2(sqrt(a), sqrt(1 - a));
  }

  double _toRad(double deg) => deg * pi / 180;

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
