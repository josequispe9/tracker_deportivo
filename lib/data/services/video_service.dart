import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:tracker_deportivo/data/services/location_service.dart';

class VideoService {
  // Local 3D renderer (ngrok URL)
  static String? _localUrl = 'https://magnesic-kecia-unpurifying.ngrok-free.dev';

  // Railway fallback (2D renderer)
  static const String _fallbackUrl = 'https://tracker-video-service-production.up.railway.app';

  // Set the local ngrok URL when server is running
  static void setLocalUrl(String url) {
    _localUrl = url;
  }

  Future<VideoResult> generateVideo({
    required List<TrackPoint> trackPoints,
    required String activityType,
    required String activityId,
    int? durationSeconds,
    double? distanceMeters,
  }) async {
    final body = jsonEncode({
      'track_points': trackPoints.map((p) => {
        'latitude': p.latitude,
        'longitude': p.longitude,
      }).toList(),
      'activity_type': activityType,
      'activity_id': activityId,
      'duration_seconds': durationSeconds,
      'distance_meters': distanceMeters,
    });

    // Try local 3D renderer first
    if (_localUrl != null) {
      final localResult = await _tryGenerate(_localUrl!, body);
      if (localResult.success) {
        return localResult;
      }
    }

    // Fallback to Railway 2D renderer
    return await _tryGenerate(_fallbackUrl, body);
  }

  Future<VideoResult> _tryGenerate(String baseUrl, String body) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/generate-video'),
        headers: {'Content-Type': 'application/json'},
        body: body,
      ).timeout(const Duration(minutes: 3));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return VideoResult(
          success: true,
          videoUrl: data['video_url'],
          durationSeconds: data['duration_seconds']?.toDouble() ?? 0,
          renderer: data['renderer'] ?? '2d',
        );
      } else {
        return VideoResult(
          success: false,
          error: 'Error: ${response.statusCode}',
        );
      }
    } catch (e) {
      return VideoResult(
        success: false,
        error: 'Error de conexión: $e',
      );
    }
  }
}

class VideoResult {
  final bool success;
  final String? videoUrl;
  final double? durationSeconds;
  final String? error;
  final String? renderer;

  VideoResult({
    required this.success,
    this.videoUrl,
    this.durationSeconds,
    this.error,
    this.renderer,
  });
}
