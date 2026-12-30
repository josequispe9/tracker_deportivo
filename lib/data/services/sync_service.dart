import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tracker_deportivo/data/services/database_service.dart';
import 'package:tracker_deportivo/data/services/location_service.dart';

class SyncService {
  final SupabaseClient _supabase;
  final DatabaseService _database;

  SyncService(this._supabase, this._database);

  Future<SyncResult> syncActivities() async {
    int uploaded = 0;
    int updated = 0;
    int failed = 0;
    final errors = <String>[];

    try {
      final activities = await _database.getActivities();

      for (final activity in activities) {
        try {
          // Get local data
          final trackPoints = await _database.getTrackPoints(activity.id);
          final splits = await _database.getSplits(activity.id);

          // Check if activity exists in cloud
          final existing = await _supabase
              .from('activities')
              .select('id')
              .eq('id', activity.id)
              .maybeSingle();

          if (existing == null) {
            // New activity - upload everything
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
              'avg_cadence': activity.avgCadence,
              'perceived_effort': activity.perceivedEffort,
              'include_in_stats': activity.includeInStats,
              'is_favorite': activity.isFavorite,
              'status': 'completed',
            });

            await _uploadTrackPoints(activity.id, trackPoints);
            await _uploadSplits(activity.id, splits);
            uploaded++;
          } else {
            // Activity exists - check for missing data
            bool didUpdate = false;

            // Check if track_points are missing
            final cloudPointsCount = await _supabase
                .from('track_points')
                .select('id')
                .eq('activity_id', activity.id)
                .count();

            if (cloudPointsCount.count == 0 && trackPoints.isNotEmpty) {
              await _uploadTrackPoints(activity.id, trackPoints);
              didUpdate = true;
            }

            // Check if splits are missing
            final cloudSplitsCount = await _supabase
                .from('splits')
                .select('id')
                .eq('activity_id', activity.id)
                .count();

            if (cloudSplitsCount.count == 0 && splits.isNotEmpty) {
              await _uploadSplits(activity.id, splits);
              didUpdate = true;
            }

            if (didUpdate) updated++;
          }
        } catch (e) {
          failed++;
          errors.add('${activity.type} ${activity.startTime}: $e');
        }
      }

      return SyncResult(
        success: true,
        uploaded: uploaded,
        updated: updated,
        failed: failed,
        total: activities.length,
        errors: errors,
      );
    } catch (e) {
      return SyncResult(
        success: false,
        uploaded: 0,
        updated: 0,
        failed: failed,
        total: 0,
        errors: ['Error de conexión: $e'],
      );
    }
  }

  Future<void> _uploadTrackPoints(String activityId, List<TrackPoint> trackPoints) async {
    if (trackPoints.isEmpty) return;

    final pointsData = trackPoints.map((p) => {
      'id': p.id,
      'activity_id': activityId,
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

  Future<void> _uploadSplits(String activityId, List<SplitRecord> splits) async {
    if (splits.isEmpty) return;

    final splitsData = splits.map((s) => {
      'activity_id': activityId,
      'km_number': s.kmNumber,
      'time_seconds': s.timeSeconds,
    }).toList();

    await _supabase.from('splits').insert(splitsData);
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
  final int updated;
  final int failed;
  final int total;
  final List<String> errors;

  SyncResult({
    required this.success,
    required this.uploaded,
    required this.updated,
    required this.failed,
    required this.total,
    required this.errors,
  });

  String get message {
    if (!success) return 'Error de sincronización';
    if (uploaded == 0 && updated == 0 && failed == 0) return 'Todo sincronizado';

    final parts = <String>[];
    if (uploaded > 0) parts.add('$uploaded nuevas');
    if (updated > 0) parts.add('$updated completadas');
    if (failed > 0) parts.add('$failed fallaron');

    return parts.join(', ');
  }
}
