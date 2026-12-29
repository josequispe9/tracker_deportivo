import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:tracker_deportivo/data/services/location_service.dart';

class VideoService {
  // TODO: Cambiar a tu URL de Railway después del deploy
  static const String _baseUrl = 'https://your-service.railway.app';

  Future<VideoResult> generateVideo({
    required List<TrackPoint> trackPoints,
    required String activityType,
    required String activityId,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/generate-video'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'track_points': trackPoints.map((p) => {
            'latitude': p.latitude,
            'longitude': p.longitude,
          }).toList(),
          'activity_type': activityType,
          'activity_id': activityId,
        }),
      ).timeout(const Duration(minutes: 2));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return VideoResult(
          success: true,
          videoUrl: data['video_url'],
          durationSeconds: data['duration_seconds']?.toDouble() ?? 0,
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

  VideoResult({
    required this.success,
    this.videoUrl,
    this.durationSeconds,
    this.error,
  });
}
