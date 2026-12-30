import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tracker_deportivo/data/services/database_service.dart';
import 'package:tracker_deportivo/data/services/location_service.dart';

class SyncService {
  final SupabaseClient _supabase;
  final DatabaseService _database;

  SyncService(this._supabase, this._database);

  Future<SyncResult> syncActivities() async {
    int uploaded = 0;
    int failed = 0;
    final errors = <String>[];

    try {
      final activities = await _database.getActivities();

      for (final activity in activities) {
        try {
          // Check if already synced
          final existing = await _supabase
              .from('activities')
              .select('id')
              .eq('id', activity.id)
              .maybeSingle();

          if (existing != null) continue;

          // Get track points and splits
          final trackPoints = await _database.getTrackPoints(activity.id);
          final splits = await _database.getSplits(activity.id);

          // Upload activity
          await _supabase.from('activities').insert({
            'id': activity.id,
            'local_id': activity.id,
            'type': activity.type,
            'title': activity.title,
            'description': activity.description,
            'start_time': activity.startTime.toIso8601String(),
            'end_time': activity.endTime.toIso8601String(),
            'duration_seconds': activity.durationSeconds,
            'distance_meters': activity.distanceMeters,
            'avg_speed_mps': activity.avgSpeed,
            'max_altitude': activity.maxAltitude,
            'min_altitude': activity.minAltitude,
            'status': 'completed',
          });

          // Upload track points in batches
          if (trackPoints.isNotEmpty) {
            final pointsData = trackPoints.map((p) => {
              'id': p.id,
              'activity_id': activity.id,
              'latitude': p.latitude,
              'longitude': p.longitude,
              'altitude': p.altitude,
              'speed': p.speed,
              'accuracy': p.accuracy,
              'heading': p.heading,
              'timestamp': p.timestamp.toIso8601String(),
              'sequence': p.sequence,
            }).toList();

            // Upload in batches of 100
            for (var i = 0; i < pointsData.length; i += 100) {
              final batch = pointsData.sublist(
                i,
                i + 100 > pointsData.length ? pointsData.length : i + 100,
              );
              await _supabase.from('track_points').insert(batch);
            }
          }

          // Upload splits
          if (splits.isNotEmpty) {
            final splitsData = splits.map((s) => {
              'activity_id': activity.id,
              'km_number': s.kmNumber,
              'time_seconds': s.timeSeconds,
            }).toList();
            await _supabase.from('splits').insert(splitsData);
          }

          uploaded++;
        } catch (e) {
          failed++;
          errors.add('${activity.type} ${activity.startTime}: $e');
        }
      }

      return SyncResult(
        success: true,
        uploaded: uploaded,
        failed: failed,
        total: activities.length,
        errors: errors,
      );
    } catch (e) {
      return SyncResult(
        success: false,
        uploaded: uploaded,
        failed: failed,
        total: 0,
        errors: ['Error de conexión: $e'],
      );
    }
  }

  Future<bool> deleteActivity(String activityId) async {
    try {
      // Delete splits first (foreign key)
      await _supabase.from('splits').delete().eq('activity_id', activityId);

      // Delete track points
      await _supabase.from('track_points').delete().eq('activity_id', activityId);

      // Delete activity
      await _supabase.from('activities').delete().eq('id', activityId);

      return true;
    } catch (e) {
      return false;
    }
  }
}

class SyncResult {
  final bool success;
  final int uploaded;
  final int failed;
  final int total;
  final List<String> errors;

  SyncResult({
    required this.success,
    required this.uploaded,
    required this.failed,
    required this.total,
    required this.errors,
  });

  String get message {
    if (!success) return 'Error de sincronización';
    if (uploaded == 0 && failed == 0) return 'Todo sincronizado';
    if (failed == 0) return '$uploaded actividades sincronizadas';
    return '$uploaded sincronizadas, $failed fallaron';
  }
}
