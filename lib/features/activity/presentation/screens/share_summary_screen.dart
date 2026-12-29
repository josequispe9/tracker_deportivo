import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:image_gallery_saver/image_gallery_saver.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:tracker_deportivo/data/services/database_service.dart';
import 'package:tracker_deportivo/data/services/location_service.dart';
import 'package:tracker_deportivo/data/services/video_service.dart';

class ShareSummaryScreen extends ConsumerStatefulWidget {
  final ActivityRecord activity;
  final List<TrackPoint> trackPoints;

  const ShareSummaryScreen({
    super.key,
    required this.activity,
    required this.trackPoints,
  });

  @override
  ConsumerState<ShareSummaryScreen> createState() => _ShareSummaryScreenState();
}

class _ShareSummaryScreenState extends ConsumerState<ShareSummaryScreen> {
  final GlobalKey _repaintKey = GlobalKey();
  bool _saving = false;
  bool _generatingVideo = false;

  Future<void> _saveToGallery() async {
    setState(() => _saving = true);

    try {
      // Request permission
      final status = await Permission.photos.request();
      if (!status.isGranted) {
        final storageStatus = await Permission.storage.request();
        if (!storageStatus.isGranted) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Permiso denegado'), backgroundColor: Colors.red),
            );
          }
          setState(() => _saving = false);
          return;
        }
      }

      // Capture widget as image
      final boundary = _repaintKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final bytes = byteData!.buffer.asUint8List();

      // Save to gallery
      final result = await ImageGallerySaver.saveImage(
        Uint8List.fromList(bytes),
        quality: 100,
        name: 'tracker_${widget.activity.type}_${DateTime.now().millisecondsSinceEpoch}',
      );

      if (mounted) {
        if (result['isSuccess'] == true) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Guardado en galería'), backgroundColor: Color(0xFF8B9A6B)),
          );
          Navigator.of(context).pop();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Error al guardar'), backgroundColor: Colors.red),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }

    setState(() => _saving = false);
  }

  Future<void> _generateVideo() async {
    setState(() => _generatingVideo = true);

    try {
      // Request permission
      final status = await Permission.photos.request();
      if (!status.isGranted) {
        final storageStatus = await Permission.storage.request();
        if (!storageStatus.isGranted) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Permiso denegado'), backgroundColor: Colors.red),
            );
          }
          setState(() => _generatingVideo = false);
          return;
        }
      }

      final videoService = VideoService();
      final result = await videoService.generateVideo(
        trackPoints: widget.trackPoints,
        activityType: widget.activity.type,
        activityId: widget.activity.id,
      );

      if (!result.success || result.videoUrl == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(result.error ?? 'Error generando video'), backgroundColor: Colors.red),
          );
        }
        setState(() => _generatingVideo = false);
        return;
      }

      // Download and save video to gallery
      final response = await http.get(Uri.parse(result.videoUrl!));
      if (response.statusCode != 200) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Error descargando video'), backgroundColor: Colors.red),
          );
        }
        setState(() => _generatingVideo = false);
        return;
      }

      final saveResult = await ImageGallerySaver.saveImage(
        Uint8List.fromList(response.bodyBytes),
        quality: 100,
        name: 'tracker_${widget.activity.type}_${DateTime.now().millisecondsSinceEpoch}.mp4',
      );

      if (mounted) {
        if (saveResult['isSuccess'] == true) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Video guardado en galería'), backgroundColor: Color(0xFF8B9A6B)),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Error guardando video'), backgroundColor: Colors.red),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }

    setState(() => _generatingVideo = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF131311),
      appBar: AppBar(
        backgroundColor: const Color(0xFF131311),
        title: const Text('Compartir', style: TextStyle(color: Colors.white)),
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: Center(
              child: RepaintBoundary(
                key: _repaintKey,
                child: _buildShareCard(),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: _saving ? null : _saveToGallery,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF8B9A6B),
                      minimumSize: const Size(0, 52),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: _saving
                        ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                        : const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.image, color: Colors.black, size: 20),
                              SizedBox(width: 8),
                              Text('IMAGEN', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w600)),
                            ],
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _generatingVideo ? null : _generateVideo,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFD4A84B),
                      minimumSize: const Size(0, 52),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: _generatingVideo
                        ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2))
                        : const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.videocam, color: Colors.black, size: 20),
                              SizedBox(width: 8),
                              Text('VIDEO', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w600)),
                            ],
                          ),
                  ),
                ),
              ],
            ),
          ),
          if (_generatingVideo)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text('Generando video... puede tardar ~30 seg', style: TextStyle(color: Color(0xFF6B6B65), fontSize: 12)),
            ),
        ],
      ),
    );
  }

  Widget _buildShareCard() {
    final activity = widget.activity;
    final points = widget.trackPoints;

    return Container(
      width: 350,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1C1C1A), Color(0xFF2A2A26)],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF3D3D36)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: _getActivityColor(activity.type).withOpacity(0.2),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _getActivityColor(activity.type)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(_getActivityIcon(activity.type), color: _getActivityColor(activity.type), size: 16),
                    const SizedBox(width: 6),
                    Text(activity.type.toUpperCase(), style: TextStyle(color: _getActivityColor(activity.type), fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 1)),
                  ],
                ),
              ),
              const Spacer(),
              Text(_formatDate(activity.startTime), style: const TextStyle(color: Color(0xFF6B6B65), fontSize: 11)),
            ],
          ),
          const SizedBox(height: 20),

          // Mini map
          Container(
            height: 180,
            decoration: BoxDecoration(
              color: const Color(0xFF131311),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF3D3D36)),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: CustomPaint(
                size: const Size(double.infinity, 180),
                painter: _TrackPainter(points, _getActivityColor(activity.type)),
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Main stats
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildStat(activity.formattedDistance, 'KM'),
              Container(width: 1, height: 40, color: const Color(0xFF3D3D36)),
              _buildStat(activity.formattedDuration, ''),
              Container(width: 1, height: 40, color: const Color(0xFF3D3D36)),
              _buildStat(activity.formattedPace, '/KM'),
            ],
          ),
          const SizedBox(height: 20),

          // Footer
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(width: 8, height: 8, decoration: const BoxDecoration(color: Color(0xFFD4A84B), shape: BoxShape.circle)),
              const SizedBox(width: 8),
              const Text('TRACKER DEPORTIVO', style: TextStyle(color: Color(0xFF6B6B65), fontSize: 10, letterSpacing: 2)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStat(String value, String unit) {
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(value, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: Colors.white, fontFamily: 'monospace')),
            if (unit.isNotEmpty) Text(' $unit', style: const TextStyle(fontSize: 12, color: Color(0xFF6B6B65))),
          ],
        ),
      ],
    );
  }

  IconData _getActivityIcon(String type) {
    switch (type) {
      case 'running': return Icons.directions_run;
      case 'hiking': return Icons.terrain;
      default: return Icons.directions_walk;
    }
  }

  Color _getActivityColor(String type) {
    switch (type) {
      case 'running': return const Color(0xFFD4A84B);
      case 'hiking': return const Color(0xFF8B9A6B);
      default: return const Color(0xFF6B6B65);
    }
  }

  String _formatDate(DateTime date) {
    final months = ['Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun', 'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic'];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }
}

class _TrackPainter extends CustomPainter {
  final List<TrackPoint> points;
  final Color color;

  _TrackPainter(this.points, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;

    // Calculate bounds
    double minLat = points.first.latitude;
    double maxLat = points.first.latitude;
    double minLon = points.first.longitude;
    double maxLon = points.first.longitude;

    for (final p in points) {
      if (p.latitude < minLat) minLat = p.latitude;
      if (p.latitude > maxLat) maxLat = p.latitude;
      if (p.longitude < minLon) minLon = p.longitude;
      if (p.longitude > maxLon) maxLon = p.longitude;
    }

    final latRange = maxLat - minLat;
    final lonRange = maxLon - minLon;
    final padding = 20.0;
    final drawWidth = size.width - padding * 2;
    final drawHeight = size.height - padding * 2;

    // Convert to screen coordinates
    List<Offset> screenPoints = [];
    for (final p in points) {
      final x = lonRange > 0 ? padding + ((p.longitude - minLon) / lonRange) * drawWidth : size.width / 2;
      final y = latRange > 0 ? padding + ((maxLat - p.latitude) / latRange) * drawHeight : size.height / 2;
      screenPoints.add(Offset(x, y));
    }

    // Draw track
    final paint = Paint()
      ..color = color
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path();
    path.moveTo(screenPoints.first.dx, screenPoints.first.dy);
    for (int i = 1; i < screenPoints.length; i++) {
      path.lineTo(screenPoints[i].dx, screenPoints[i].dy);
    }
    canvas.drawPath(path, paint);

    // Draw start point
    canvas.drawCircle(screenPoints.first, 6, Paint()..color = const Color(0xFF8B9A6B));
    canvas.drawCircle(screenPoints.first, 4, Paint()..color = Colors.white);

    // Draw end point
    canvas.drawCircle(screenPoints.last, 6, Paint()..color = color);
    canvas.drawCircle(screenPoints.last, 4, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
