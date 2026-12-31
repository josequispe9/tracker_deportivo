import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart' hide Size;
import 'package:tracker_deportivo/data/services/location_service.dart';
import 'package:tracker_deportivo/data/services/notification_service.dart';
import 'package:tracker_deportivo/features/activity/presentation/providers/activity_provider.dart';
import 'package:tracker_deportivo/features/activity/presentation/screens/share_summary_screen.dart';

class RecordingScreen extends ConsumerStatefulWidget {
  final String activityType;

  const RecordingScreen({super.key, required this.activityType});

  @override
  ConsumerState<RecordingScreen> createState() => _RecordingScreenState();
}

class _RecordingScreenState extends ConsumerState<RecordingScreen> with WidgetsBindingObserver {
  MapboxMap? _mapboxMap;
  PolylineAnnotationManager? _polylineManager;
  PointAnnotationManager? _pointManager;
  bool _followUser = true;
  String _mapStyle = 'mapbox://styles/mapbox/outdoors-v12';
  bool _is3DEnabled = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkNightMode();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final activityNotifier = ref.read(activityProvider.notifier);

    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      // App going to background - save state
      activityNotifier.saveSessionState();
    } else if (state == AppLifecycleState.resumed) {
      // App coming back - the state should be preserved in memory
      // But if Android killed the app, the state would need to be restored
      // This is handled by checking for active session on app start
    }
  }

  void _checkNightMode() {
    final hour = DateTime.now().hour;
    if (hour < 6 || hour >= 20) {
      setState(() => _mapStyle = 'mapbox://styles/mapbox/dark-v11');
    }
  }

  void _onMapCreated(MapboxMap mapboxMap) async {
    _mapboxMap = mapboxMap;
    _polylineManager = await mapboxMap.annotations.createPolylineAnnotationManager();
    _pointManager = await mapboxMap.annotations.createPointAnnotationManager();

    // Ocultar ornamentos del mapa
    await mapboxMap.scaleBar.updateSettings(ScaleBarSettings(enabled: false));
    await mapboxMap.logo.updateSettings(LogoSettings(enabled: false));
    await mapboxMap.attribution.updateSettings(AttributionSettings(enabled: false));

    // Wait for map style to fully load before enabling 3D
    await Future.delayed(const Duration(milliseconds: 500));
    if (_is3DEnabled) await _enable3DTerrain();

    final locationService = ref.read(locationServiceProvider);
    final position = await locationService.getCurrentPosition();
    if (position != null) {
      // Add current position marker
      await _pointManager?.create(PointAnnotationOptions(
        geometry: Point(coordinates: Position(position.longitude, position.latitude)),
        iconSize: 0.15,
        iconColor: Colors.blue.value,
      ));

      await mapboxMap.flyTo(
        CameraOptions(
          center: Point(coordinates: Position(position.longitude, position.latitude)),
          zoom: 16.0,
          pitch: _is3DEnabled ? 60.0 : 0.0,
        ),
        MapAnimationOptions(duration: 1000),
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

  Future<void> _centerOnCurrentPosition() async {
    setState(() => _followUser = true);

    final locationService = ref.read(locationServiceProvider);
    final position = await locationService.getCurrentPosition();

    if (position != null && _mapboxMap != null) {
      await _mapboxMap!.flyTo(
        CameraOptions(
          center: Point(coordinates: Position(position.longitude, position.latitude)),
          zoom: 16.0,
          pitch: _is3DEnabled ? 60.0 : 0.0,
          bearing: position.heading,
        ),
        MapAnimationOptions(duration: 500),
      );
    }
  }

  void _updateTrackOnMap(List<TrackPoint> points) async {
    if (_mapboxMap == null || _polylineManager == null) return;

    await _polylineManager!.deleteAll();
    await _pointManager?.deleteAll();

    if (points.length >= 2) {
      final coordinates = points.map((p) => Position(p.longitude, p.latitude)).toList();
      await _polylineManager!.create(PolylineAnnotationOptions(
        geometry: LineString(coordinates: coordinates),
        lineColor: 0xFFD4A84B.toInt(),
        lineWidth: 4.0,
      ));
    }

    if (points.isNotEmpty) {
      // Start marker (green)
      await _pointManager?.create(PointAnnotationOptions(
        geometry: Point(coordinates: Position(points.first.longitude, points.first.latitude)),
        iconSize: 0.12,
        iconColor: const Color(0xFF8B9A6B).value,
      ));

      // Current position marker (blue pulsing effect simulated with larger icon)
      final lastPoint = points.last;
      await _pointManager?.create(PointAnnotationOptions(
        geometry: Point(coordinates: Position(lastPoint.longitude, lastPoint.latitude)),
        iconSize: 0.15,
        iconColor: const Color(0xFF4A90D9).value,
      ));

      if (_followUser) {
        await _mapboxMap!.flyTo(
          CameraOptions(
            center: Point(coordinates: Position(lastPoint.longitude, lastPoint.latitude)),
            zoom: 16.0,
            pitch: _is3DEnabled ? 60.0 : 0.0,
            bearing: lastPoint.heading ?? 0.0,
          ),
          MapAnimationOptions(duration: 500),
        );
      }
    }
  }

  void _toggleMapStyle() async {
    setState(() {
      if (_mapStyle.contains('outdoors')) {
        _mapStyle = 'mapbox://styles/mapbox/satellite-streets-v12';
      } else if (_mapStyle.contains('satellite')) {
        _mapStyle = 'mapbox://styles/mapbox/dark-v11';
      } else {
        _mapStyle = 'mapbox://styles/mapbox/outdoors-v12';
      }
    });
    await _mapboxMap?.loadStyleURI(_mapStyle);
    if (_is3DEnabled) await _enable3DTerrain();
  }

  void _toggle3D() async {
    setState(() => _is3DEnabled = !_is3DEnabled);
    if (_is3DEnabled) {
      await _enable3DTerrain();
      await _mapboxMap?.flyTo(CameraOptions(pitch: 60.0), MapAnimationOptions(duration: 500));
    } else {
      await _mapboxMap?.flyTo(CameraOptions(pitch: 0.0), MapAnimationOptions(duration: 500));
    }
  }

  @override
  Widget build(BuildContext context) {
    final activity = ref.watch(activityProvider);
    final isRecording = activity.status == ActivityStatus.recording;
    final isPaused = activity.status == ActivityStatus.paused;

    ref.listen<ActivityState>(activityProvider, (previous, next) {
      if (previous?.trackPoints.length != next.trackPoints.length) {
        _updateTrackOnMap(next.trackPoints);
      }
      // Update notification on track change or status change
      if (next.status == ActivityStatus.recording || next.status == ActivityStatus.paused) {
        NotificationService.updateStats(
          distance: next.formattedDistance,
          duration: next.formattedDuration,
          pace: next.currentPace,
          isPaused: next.status == ActivityStatus.paused,
        );
      }
    });

    return Scaffold(
      backgroundColor: const Color(0xFF131311),
      body: Stack(
        children: [
          // Fullscreen Map
          MapWidget(
            key: const ValueKey('mapbox'),
            styleUri: _mapStyle,
            cameraOptions: CameraOptions(
              center: Point(coordinates: Position(-58.3816, -34.6037)),
              zoom: 15.0,
              pitch: _is3DEnabled ? 60.0 : 0.0,
            ),
            onMapCreated: _onMapCreated,
            onScrollListener: (_) => setState(() => _followUser = false),
          ),

          // Top controls
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildMapButton(Icons.close, () => _showExitConfirmation(context)),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.6),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(children: [
                      Container(width: 8, height: 8, decoration: BoxDecoration(
                        color: isRecording ? const Color(0xFFC9463D) : const Color(0xFFD4A84B),
                        shape: BoxShape.circle,
                      )),
                      const SizedBox(width: 6),
                      Text(isRecording ? 'REC' : (isPaused ? 'PAUSA' : '...'),
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white, letterSpacing: 1)),
                    ]),
                  ),
                  _buildMapButton(Icons.layers, _toggleMapStyle),
                ],
              ),
            ),
          ),

          // Right side controls
          Positioned(
            right: 12,
            bottom: 200,
            child: Column(children: [
              _buildMapButton(_is3DEnabled ? Icons.view_in_ar : Icons.map, _toggle3D, highlight: _is3DEnabled),
              const SizedBox(height: 8),
              _buildMapButton(Icons.my_location, () => _centerOnCurrentPosition(), highlight: _followUser),
            ]),
          ),

          // Bottom stats overlay
          Positioned(
            left: 12,
            right: 12,
            bottom: 100,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.7),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildOverlayStat(activity.formattedDistance, 'KM'),
                  Container(width: 1, height: 30, color: Colors.white24),
                  _buildOverlayStat(activity.formattedDuration, ''),
                  Container(width: 1, height: 30, color: Colors.white24),
                  _buildOverlayStat(activity.currentPace, '/KM'),
                ],
              ),
            ),
          ),

          // Auto-pause indicator
          if (activity.isAutoPaused)
            Positioned(
              left: 12,
              right: 12,
              bottom: 170,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFD4A84B).withOpacity(0.9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.pause, color: Colors.black, size: 14),
                  SizedBox(width: 6),
                  Text('AUTO-PAUSA', style: TextStyle(color: Colors.black, fontSize: 11, fontWeight: FontWeight.w600)),
                ]),
              ),
            ),

          // Control buttons
          Positioned(
            left: 0,
            right: 0,
            bottom: 20,
            child: SafeArea(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (isRecording || isPaused) ...[
                    _buildControlButton(
                      icon: isPaused ? Icons.play_arrow : Icons.pause,
                      size: 50,
                      color: const Color(0xFFD4A84B),
                      onPressed: () async {
                        isPaused
                          ? await ref.read(activityProvider.notifier).resumeActivity()
                          : await ref.read(activityProvider.notifier).pauseActivity();
                      },
                    ),
                    const SizedBox(width: 20),
                  ],
                  _buildControlButton(
                    icon: (isRecording || isPaused) ? Icons.stop : Icons.play_arrow,
                    size: 64,
                    color: (isRecording || isPaused) ? const Color(0xFFC9463D) : const Color(0xFF8B9A6B),
                    onPressed: () async {
                      if (isRecording || isPaused) {
                        await NotificationService.cancel();
                        await ref.read(activityProvider.notifier).stopActivity();
                        _showSummary(context);
                      } else {
                        await ref.read(activityProvider.notifier).startActivity(widget.activityType);
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMapButton(IconData icon, VoidCallback onPressed, {bool highlight = false}) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        width: 40, height: 40,
        decoration: BoxDecoration(
          color: highlight ? const Color(0xFFD4A84B) : Colors.black.withOpacity(0.6),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: highlight ? Colors.black : Colors.white, size: 20),
      ),
    );
  }

  Widget _buildOverlayStat(String value, String unit) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: Colors.white, fontFamily: 'monospace')),
        if (unit.isNotEmpty) Text(' $unit', style: const TextStyle(fontSize: 11, color: Colors.white60)),
      ],
    );
  }

  Widget _buildControlButton({required IconData icon, required double size, required Color color, required VoidCallback onPressed}) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        width: size, height: size,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(size / 2),
          boxShadow: [BoxShadow(color: color.withOpacity(0.4), blurRadius: 12, offset: const Offset(0, 4))],
        ),
        child: Icon(icon, color: Colors.white, size: size * 0.45),
      ),
    );
  }

  void _showExitConfirmation(BuildContext context) {
    final activity = ref.read(activityProvider);
    if (activity.status == ActivityStatus.idle) { Navigator.of(context).pop(); return; }
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2A2A26),
        title: const Text('Cancelar?', style: TextStyle(color: Colors.white)),
        content: const Text('Se perderán los datos.', style: TextStyle(color: Colors.white70)),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('No', style: TextStyle(color: Color(0xFF8B9A6B)))),
          TextButton(onPressed: () async {
            await NotificationService.cancel();
            await ref.read(activityProvider.notifier).resetActivity();
            Navigator.of(context).pop();
            Navigator.of(context).pop();
          }, child: const Text('Sí', style: TextStyle(color: Color(0xFFC9463D)))),
        ],
      ),
    );
  }

  void _showSummary(BuildContext context) {
    final activity = ref.read(activityProvider);
    final trackPointsCopy = List<TrackPoint>.from(activity.trackPoints);
    final titleController = TextEditingController();
    final descriptionController = TextEditingController();
    int? selectedEffort;
    bool includeInStats = true;

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1C1C1A),
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: Container(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.check_circle, color: Color(0xFF8B9A6B), size: 48),
              const SizedBox(height: 16),
              const Text('COMPLETADO', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white60, letterSpacing: 2)),
              const SizedBox(height: 20),
              Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                _buildSummaryStat('DIST', '${activity.formattedDistance} km'),
                _buildSummaryStat('TIME', activity.formattedDuration),
                _buildSummaryStat('PACE', '${activity.formattedPace} /km'),
              ]),
              const SizedBox(height: 20),
              // Effort selector
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('ESFUERZO PERCIBIDO', style: TextStyle(color: Color(0xFF6B6B65), fontSize: 10, letterSpacing: 1)),
                      if (selectedEffort != null)
                        Text(_getEffortLabel(selectedEffort!), style: TextStyle(color: _getEffortColor(selectedEffort!), fontSize: 11, fontWeight: FontWeight.w600)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: List.generate(10, (index) {
                      final effort = index + 1;
                      final isSelected = selectedEffort == effort;
                      return GestureDetector(
                        onTap: () => setModalState(() => selectedEffort = effort),
                        child: Container(
                          width: 28, height: 36,
                          decoration: BoxDecoration(
                            color: isSelected ? _getEffortColor(effort) : _getEffortColor(effort).withOpacity(0.2),
                            borderRadius: BorderRadius.circular(6),
                            border: isSelected ? Border.all(color: Colors.white, width: 2) : null,
                          ),
                          child: Center(child: Text('$effort', style: TextStyle(color: isSelected ? Colors.white : _getEffortColor(effort), fontSize: 11, fontWeight: FontWeight.bold))),
                        ),
                      );
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // Include in stats toggle
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Incluir en estadísticas', style: TextStyle(color: Colors.white70, fontSize: 13)),
                    Switch(
                      value: includeInStats,
                      onChanged: (v) => setModalState(() => includeInStats = v),
                      activeColor: const Color(0xFF8B9A6B),
                      activeTrackColor: const Color(0xFF8B9A6B).withOpacity(0.3),
                      inactiveThumbColor: const Color(0xFF6B6B65),
                      inactiveTrackColor: const Color(0xFF3D3D36),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: titleController,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Título (opcional)',
                  hintStyle: const TextStyle(color: Colors.white38),
                  filled: true,
                  fillColor: Colors.white.withOpacity(0.1),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descriptionController,
                style: const TextStyle(color: Colors.white),
                maxLines: 2,
                decoration: InputDecoration(
                  hintText: 'Descripción (opcional)',
                  hintStyle: const TextStyle(color: Colors.white38),
                  filled: true,
                  fillColor: Colors.white.withOpacity(0.1),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
              ),
              const SizedBox(height: 24),
              Row(children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: () async {
                      final title = titleController.text.trim().isEmpty ? null : titleController.text.trim();
                      final description = descriptionController.text.trim().isEmpty ? null : descriptionController.text.trim();
                      final saved = await ref.read(activityProvider.notifier).saveActivity(title: title, description: description, perceivedEffort: selectedEffort, includeInStats: includeInStats);
                      if (saved && ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Guardado'), backgroundColor: Color(0xFF8B9A6B)));
                      }
                      await ref.read(activityProvider.notifier).resetActivity();
                      if (ctx.mounted) { Navigator.of(ctx).pop(); Navigator.of(context).pop(); }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF8B9A6B),
                      minimumSize: const Size(0, 48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                    ),
                    child: const Text('GUARDAR', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w600)),
                  ),
                ),
              const SizedBox(width: 12),
              ElevatedButton(
                onPressed: () async {
                  final title = titleController.text.trim().isEmpty ? null : titleController.text.trim();
                  final description = descriptionController.text.trim().isEmpty ? null : descriptionController.text.trim();
                  final saved = await ref.read(activityProvider.notifier).saveActivity(title: title, description: description, perceivedEffort: selectedEffort, includeInStats: includeInStats);
                  if (!saved) return;

                  final db = ref.read(databaseServiceProvider);
                  final activities = await db.getActivities();
                  if (activities.isEmpty) return;

                  final savedActivity = activities.first;
                  await ref.read(activityProvider.notifier).resetActivity();

                  if (ctx.mounted) {
                    Navigator.of(ctx).pop();
                    Navigator.of(context).pushReplacement(
                      MaterialPageRoute(builder: (_) => ShareSummaryScreen(
                        activity: savedActivity,
                        trackPoints: trackPointsCopy,
                      )),
                    );
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFD4A84B),
                  minimumSize: const Size(56, 48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                  padding: EdgeInsets.zero,
                ),
                child: const Icon(Icons.share, color: Colors.black),
              ),
            ]),
              const SizedBox(height: 32),
            ]),
          ),
        ),
      ),
    );
  }

  String _getEffortLabel(int effort) {
    const labels = ['Muy fácil', 'Fácil', 'Ligero', 'Moderado', 'Algo difícil', 'Difícil', 'Muy difícil', 'Intenso', 'Muy intenso', 'Máximo'];
    return labels[effort - 1];
  }

  Color _getEffortColor(int effort) {
    if (effort <= 3) return const Color(0xFF8B9A6B);
    if (effort <= 5) return const Color(0xFFD4A84B);
    if (effort <= 7) return const Color(0xFFE07B39);
    return const Color(0xFFC9463D);
  }

  Widget _buildSummaryStat(String label, String value) {
    return Column(children: [
      Text(label, style: const TextStyle(fontSize: 10, color: Colors.white38, letterSpacing: 1)),
      const SizedBox(height: 4),
      Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: Colors.white)),
    ]);
  }
}
