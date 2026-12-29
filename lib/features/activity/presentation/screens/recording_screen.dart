import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:tracker_deportivo/core/constants/supabase_config.dart';
import 'package:tracker_deportivo/data/services/location_service.dart';
import 'package:tracker_deportivo/features/activity/presentation/providers/activity_provider.dart';

class RecordingScreen extends ConsumerStatefulWidget {
  final String activityType;

  const RecordingScreen({
    super.key,
    required this.activityType,
  });

  @override
  ConsumerState<RecordingScreen> createState() => _RecordingScreenState();
}

class _RecordingScreenState extends ConsumerState<RecordingScreen> {
  final MapController _mapController = MapController();
  bool _followUser = true;
  String _mapStyle = 'outdoors-v12';
  bool _nightMode = false;

  @override
  void initState() {
    super.initState();
    _checkNightMode();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(activityProvider.notifier).startActivity(widget.activityType);
    });
  }

  void _checkNightMode() {
    final hour = DateTime.now().hour;
    final isNight = hour < 6 || hour >= 20;
    if (isNight && _mapStyle == 'outdoors-v12') {
      setState(() {
        _nightMode = true;
        _mapStyle = 'dark-v11';
      });
    }
  }

  void _centerOnTrack(List<TrackPoint> points) {
    if (!_followUser || points.isEmpty) return;

    final lastPoint = points.last;
    _mapController.move(
      LatLng(lastPoint.latitude, lastPoint.longitude),
      16.0,
    );
  }

  void _toggleMapStyle() {
    setState(() {
      if (_mapStyle == 'outdoors-v12') {
        _mapStyle = 'satellite-streets-v12';
      } else if (_mapStyle == 'satellite-streets-v12') {
        _mapStyle = 'dark-v11';
      } else {
        _mapStyle = 'outdoors-v12';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final activity = ref.watch(activityProvider);
    final isRecording = activity.status == ActivityStatus.recording;
    final isPaused = activity.status == ActivityStatus.paused;

    ref.listen<ActivityState>(activityProvider, (previous, next) {
      if (previous?.trackPoints.length != next.trackPoints.length) {
        _centerOnTrack(next.trackPoints);
      }
    });

    // Mapbox tile URL with your token
    final mapboxUrl = 'https://api.mapbox.com/styles/v1/mapbox/$_mapStyle/tiles/{z}/{x}/{y}@2x?access_token=${MapboxConfig.publicToken}';

    return Scaffold(
      backgroundColor: const Color(0xFF131311),
      body: SafeArea(
        child: Column(
          children: [
            // Top bar
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildIconButton(
                    icon: Icons.close,
                    onPressed: () => _showExitConfirmation(context),
                  ),
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: isRecording ? const Color(0xFFC9463D) : const Color(0xFFD4A84B),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        isRecording ? 'REC' : (isPaused ? 'PAUSA' : 'LISTO'),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFD4A84B),
                          letterSpacing: 2,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ],
                  ),
                  _buildIconButton(
                    icon: Icons.camera_alt,
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Foto capturada')),
                      );
                    },
                    color: const Color(0xFF8B9A6B),
                  ),
                ],
              ),
            ),

            // Map with Mapbox tiles
            Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF3D3D36)),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  children: [
                    FlutterMap(
                      mapController: _mapController,
                      options: MapOptions(
                        initialCenter: const LatLng(-34.6037, -58.3816),
                        initialZoom: 15.0,
                        onPositionChanged: (position, hasGesture) {
                          if (hasGesture) {
                            setState(() => _followUser = false);
                          }
                        },
                      ),
                      children: [
                        // Mapbox Outdoors tiles (beautiful terrain style)
                        TileLayer(
                          urlTemplate: mapboxUrl,
                          userAgentPackageName: 'com.trackerdeportivo.app',
                          tileSize: 512,
                          zoomOffset: -1,
                        ),

                        // Track polyline
                        if (activity.trackPoints.length >= 2)
                          PolylineLayer(
                            polylines: [
                              Polyline(
                                points: activity.trackPoints
                                    .map((p) => LatLng(p.latitude, p.longitude))
                                    .toList(),
                                color: const Color(0xFFD4A84B),
                                strokeWidth: 4.0,
                              ),
                            ],
                          ),

                        // Markers
                        MarkerLayer(
                          markers: [
                            if (activity.trackPoints.isNotEmpty)
                              Marker(
                                point: LatLng(
                                  activity.trackPoints.first.latitude,
                                  activity.trackPoints.first.longitude,
                                ),
                                width: 20,
                                height: 20,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF8B9A6B),
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Colors.white, width: 2),
                                  ),
                                ),
                              ),
                            if (activity.trackPoints.isNotEmpty)
                              Marker(
                                point: LatLng(
                                  activity.trackPoints.last.latitude,
                                  activity.trackPoints.last.longitude,
                                ),
                                width: 24,
                                height: 24,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFD4A84B),
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Colors.white, width: 3),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFFD4A84B).withOpacity(0.5),
                                        blurRadius: 10,
                                        spreadRadius: 2,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),

                    // GPS overlay
                    Positioned(
                      top: 12,
                      left: 12,
                      child: _buildInfoChip(
                        'GPS',
                        '±${activity.accuracy?.toStringAsFixed(1) ?? '--'}m',
                        activity.accuracy != null && activity.accuracy! < 10
                            ? const Color(0xFF8B9A6B)
                            : const Color(0xFFD4A84B),
                      ),
                    ),

                    Positioned(
                      top: 12,
                      right: 12,
                      child: _buildInfoChip(
                        'ALT',
                        '${activity.currentAltitude?.toStringAsFixed(0) ?? '--'}m',
                        const Color(0xFF6B6B65),
                      ),
                    ),

                    if (activity.trackPoints.isNotEmpty)
                      Positioned(
                        bottom: 12,
                        left: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.7),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            '${activity.trackPoints.last.latitude.toStringAsFixed(4)}, ${activity.trackPoints.last.longitude.toStringAsFixed(4)}',
                            style: const TextStyle(
                              fontSize: 10,
                              color: Color(0xFF6B6B65),
                              fontFamily: 'monospace',
                            ),
                          ),
                        ),
                      ),

                    // Map style toggle
                    Positioned(
                      bottom: 50,
                      right: 12,
                      child: GestureDetector(
                        onTap: _toggleMapStyle,
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.7),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Icon(
                            _mapStyle == 'outdoors-v12' ? Icons.satellite_alt : Icons.terrain,
                            size: 20,
                            color: const Color(0xFFD4A84B),
                          ),
                        ),
                      ),
                    ),

                    // Re-center button
                    if (!_followUser)
                      Positioned(
                        bottom: 12,
                        right: 12,
                        child: GestureDetector(
                          onTap: () {
                            setState(() => _followUser = true);
                            _centerOnTrack(activity.trackPoints);
                          },
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFD4A84B),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Icon(
                              Icons.my_location,
                              size: 20,
                              color: Color(0xFF131311),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),

            // Stats
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: Color(0xFF1C1C1A),
                border: Border(top: BorderSide(color: Color(0xFF3D3D36))),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: _buildStat('DIST', activity.formattedDistance, 'KM')),
                      Container(width: 1, height: 50, color: const Color(0xFF3D3D36)),
                      Expanded(child: _buildStat('TIME', activity.formattedDuration, '')),
                      Container(width: 1, height: 50, color: const Color(0xFF3D3D36)),
                      Expanded(child: _buildStat('PACE', activity.formattedPace, '/KM')),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2A2A26),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFF3D3D36)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildMiniStat('SPD', activity.formattedSpeed, 'km/h'),
                        _buildMiniStat('ALT', '${activity.currentAltitude?.toStringAsFixed(0) ?? '--'}', 'm'),
                        _buildMiniStat('PTS', '${activity.trackPoints.length}', ''),
                      ],
                    ),
                  ),
                  // Splits section
                  if (activity.splits.isNotEmpty || activity.currentKm > 0) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2A2A26),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFF3D3D36)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('SPLITS', style: TextStyle(fontSize: 10, color: Color(0xFF6B6B65), letterSpacing: 1)),
                              Text('KM ${activity.currentKm + 1}', style: const TextStyle(fontSize: 10, color: Color(0xFFD4A84B), fontFamily: 'monospace')),
                            ],
                          ),
                          const SizedBox(height: 8),
                          // Current km progress bar
                          ClipRRect(
                            borderRadius: BorderRadius.circular(2),
                            child: LinearProgressIndicator(
                              value: activity.currentKmProgress,
                              backgroundColor: const Color(0xFF3D3D36),
                              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFD4A84B)),
                              minHeight: 4,
                            ),
                          ),
                          if (activity.splits.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              children: activity.splits.map((split) => Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1C1C1A),
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(color: const Color(0xFF3D3D36)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text('${split.kmNumber}', style: const TextStyle(fontSize: 10, color: Color(0xFF6B6B65), fontFamily: 'monospace')),
                                    const SizedBox(width: 4),
                                    Text(split.formattedPace, style: const TextStyle(fontSize: 12, color: Color(0xFFE8E4DB), fontFamily: 'monospace', fontWeight: FontWeight.w600)),
                                  ],
                                ),
                              )).toList(),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  // Predictions
                  if (activity.distanceMeters > 500) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2A2A26),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFF3D3D36)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('PREDICCION', style: TextStyle(fontSize: 10, color: Color(0xFF6B6B65), letterSpacing: 1)),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _buildPrediction('5K', activity.predicted5K),
                              _buildPrediction('10K', activity.predicted10K),
                              _buildPrediction('21K', activity.predictedHalfMarathon),
                              _buildPrediction('42K', activity.predictedMarathon),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Auto-pause indicator
            if (activity.isAutoPaused)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 8),
                color: const Color(0xFFD4A84B).withOpacity(0.2),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.pause_circle, color: Color(0xFFD4A84B), size: 16),
                    SizedBox(width: 8),
                    Text('AUTO-PAUSA', style: TextStyle(color: Color(0xFFD4A84B), fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 1)),
                  ],
                ),
              ),

            // Control buttons
            Container(
              padding: const EdgeInsets.fromLTRB(32, 20, 32, 40),
              color: const Color(0xFF131311),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (isRecording || isPaused) ...[
                    _buildControlButton(
                      icon: isPaused ? Icons.play_arrow : Icons.pause,
                      size: 56,
                      color: const Color(0xFFD4A84B),
                      onPressed: () async {
                        if (isPaused) {
                          await ref.read(activityProvider.notifier).resumeActivity();
                        } else {
                          await ref.read(activityProvider.notifier).pauseActivity();
                        }
                      },
                    ),
                    const SizedBox(width: 24),
                  ],
                  _buildControlButton(
                    icon: (isRecording || isPaused) ? Icons.stop : Icons.play_arrow,
                    size: 80,
                    color: (isRecording || isPaused) ? const Color(0xFFC9463D) : const Color(0xFF8B9A6B),
                    onPressed: () async {
                      if (isRecording || isPaused) {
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

            if (activity.errorMessage != null)
              Container(
                padding: const EdgeInsets.all(12),
                color: const Color(0xFFC9463D).withOpacity(0.2),
                child: Text(
                  activity.errorMessage!,
                  style: const TextStyle(color: Color(0xFFC9463D), fontSize: 12),
                  textAlign: TextAlign.center,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildIconButton({required IconData icon, required VoidCallback onPressed, Color color = const Color(0xFF6B6B65)}) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        width: 44, height: 44,
        decoration: BoxDecoration(color: const Color(0xFF1C1C1A), border: Border.all(color: const Color(0xFF3D3D36)), borderRadius: BorderRadius.circular(6)),
        child: Icon(icon, color: color, size: 20),
      ),
    );
  }

  Widget _buildInfoChip(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: Colors.black.withOpacity(0.7), borderRadius: BorderRadius.circular(4)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: TextStyle(fontSize: 9, color: color, fontFamily: 'monospace', letterSpacing: 1)),
          Text(value, style: const TextStyle(fontSize: 12, color: Color(0xFFE8E4DB), fontFamily: 'monospace')),
        ],
      ),
    );
  }

  Widget _buildStat(String label, String value, String unit) {
    return Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: Color(0xFF6B6B65), letterSpacing: 1.5, fontFamily: 'monospace')),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(value, style: const TextStyle(fontFamily: 'monospace', fontSize: 32, fontWeight: FontWeight.w700, color: Color(0xFFE8E4DB))),
            if (unit.isNotEmpty) Text(' $unit', style: const TextStyle(fontSize: 12, color: Color(0xFF6B6B65), fontFamily: 'monospace')),
          ],
        ),
      ],
    );
  }

  Widget _buildMiniStat(String label, String value, String unit) {
    return Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 9, color: Color(0xFF6B6B65), fontFamily: 'monospace', letterSpacing: 1)),
        const SizedBox(height: 2),
        Text('$value${unit.isNotEmpty ? ' $unit' : ''}', style: const TextStyle(fontSize: 14, color: Color(0xFFE8E4DB), fontFamily: 'monospace', fontWeight: FontWeight.w600)),
      ],
    );
  }

  Widget _buildPrediction(String distance, String time) {
    return Column(
      children: [
        Text(distance, style: const TextStyle(fontSize: 10, color: Color(0xFF6B6B65), fontFamily: 'monospace')),
        const SizedBox(height: 2),
        Text(time, style: const TextStyle(fontSize: 14, color: Color(0xFFD4A84B), fontFamily: 'monospace', fontWeight: FontWeight.w600)),
      ],
    );
  }

  Widget _buildControlButton({required IconData icon, required double size, required Color color, required VoidCallback onPressed}) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        width: size, height: size,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8), boxShadow: [BoxShadow(color: color.withOpacity(0.3), blurRadius: 20, offset: const Offset(0, 4))]),
        child: Icon(icon, color: const Color(0xFFE8E4DB), size: size * 0.4),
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
        title: const Text('Cancelar operacion?', style: TextStyle(color: Color(0xFFE8E4DB))),
        content: const Text('Se perderan los datos registrados.', style: TextStyle(color: Color(0xFF6B6B65))),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Continuar', style: TextStyle(color: Color(0xFF8B9A6B)))),
          TextButton(onPressed: () async { await ref.read(activityProvider.notifier).resetActivity(); Navigator.of(context).pop(); Navigator.of(context).pop(); }, child: const Text('Descartar', style: TextStyle(color: Color(0xFFC9463D)))),
        ],
      ),
    );
  }

  void _showSummary(BuildContext context) {
    final activity = ref.read(activityProvider);
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1C1C1A),
      isScrollControlled: true,
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 64, height: 64, decoration: BoxDecoration(color: const Color(0xFF2A3328), border: Border.all(color: const Color(0xFF8B9A6B), width: 2), borderRadius: BorderRadius.circular(8)), child: const Icon(Icons.check, color: Color(0xFF8B9A6B), size: 32)),
            const SizedBox(height: 20),
            const Text('MISION COMPLETADA', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Color(0xFF6B6B65), letterSpacing: 2)),
            const SizedBox(height: 24),
            Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [_buildSummaryStat('DIST', '${activity.formattedDistance} KM'), _buildSummaryStat('TIME', activity.formattedDuration), _buildSummaryStat('PACE', '${activity.formattedPace} /KM')]),
            const SizedBox(height: 24),
            Text('${activity.trackPoints.length} puntos GPS registrados', style: const TextStyle(color: Color(0xFF6B6B65), fontSize: 12)),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () async {
                final saved = await ref.read(activityProvider.notifier).saveActivity();
                if (saved && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Actividad guardada'), backgroundColor: Color(0xFF8B9A6B)),
                  );
                }
                await ref.read(activityProvider.notifier).resetActivity();
                if (context.mounted) {
                  Navigator.of(context).pop();
                  Navigator.of(context).pop();
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF8B9A6B), minimumSize: const Size(double.infinity, 52), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
              child: const Text('GUARDAR', style: TextStyle(color: Color(0xFF1C1C1A), fontWeight: FontWeight.w600, letterSpacing: 1)),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryStat(String label, String value) {
    return Column(children: [
      Text(label, style: const TextStyle(fontSize: 10, color: Color(0xFF6B6B65), fontFamily: 'monospace', letterSpacing: 1)),
      const SizedBox(height: 4),
      Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Color(0xFFE8E4DB), fontFamily: 'monospace')),
    ]);
  }
}
