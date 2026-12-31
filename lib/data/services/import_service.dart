import 'dart:io';
import 'dart:math';
import 'package:gpx/gpx.dart';
import 'package:tracker_deportivo/data/services/database_service.dart';
import 'package:tracker_deportivo/data/services/location_service.dart';

class ImportResult {
  final int imported;
  final int skipped;
  final int failed;
  final List<String> errors;
  final List<int> newRecordDistances;

  ImportResult({
    required this.imported,
    required this.skipped,
    required this.failed,
    required this.errors,
    required this.newRecordDistances,
  });
}

class ImportService {
  final DatabaseService _db;

  ImportService(this._db);

  Future<ImportResult> importGpxFiles(List<File> files, {
    String defaultType = 'running',
    bool includeInStats = true,
  }) async {
    int imported = 0;
    int skipped = 0;
    int failed = 0;
    final errors = <String>[];
    final allNewRecords = <int>[];

    for (final file in files) {
      try {
        final result = await _importSingleGpx(file, defaultType, includeInStats);
        if (result == null) {
          skipped++;
        } else {
          imported++;
          allNewRecords.addAll(result);
        }
      } catch (e) {
        failed++;
        errors.add('${file.path.split('/').last}: $e');
      }
    }

    return ImportResult(
      imported: imported,
      skipped: skipped,
      failed: failed,
      errors: errors,
      newRecordDistances: allNewRecords,
    );
  }

  Future<List<int>?> _importSingleGpx(File file, String defaultType, bool includeInStats) async {
    final content = await file.readAsString();
    final gpx = GpxReader().fromString(content);

    // Get track points from GPX
    final List<Wpt> wpts = [];
    for (final track in gpx.trks) {
      for (final segment in track.trksegs) {
        wpts.addAll(segment.trkpts);
      }
    }

    if (wpts.length < 2) return null;

    // Convert to TrackPoints
    final trackPoints = <TrackPoint>[];
    for (int i = 0; i < wpts.length; i++) {
      final wpt = wpts[i];
      if (wpt.lat == null || wpt.lon == null || wpt.time == null) continue;

      double? speed;
      if (i > 0 && wpts[i - 1].time != null) {
        final prevWpt = wpts[i - 1];
        final dist = _haversine(prevWpt.lat!, prevWpt.lon!, wpt.lat!, wpt.lon!);
        final timeDiff = wpt.time!.difference(prevWpt.time!).inSeconds;
        if (timeDiff > 0) {
          speed = dist / timeDiff;
        }
      }

      trackPoints.add(TrackPoint(
        id: '${wpt.time!.millisecondsSinceEpoch}_$i',
        latitude: wpt.lat!,
        longitude: wpt.lon!,
        altitude: wpt.ele,
        speed: speed,
        accuracy: null,
        heading: null,
        timestamp: wpt.time!,
        sequence: i,
      ));
    }

    if (trackPoints.length < 2) return null;

    // Calculate stats
    final startTime = trackPoints.first.timestamp;
    final endTime = trackPoints.last.timestamp;
    final durationSeconds = endTime.difference(startTime).inSeconds;

    double totalDistance = 0;
    double? maxAlt, minAlt;
    for (int i = 0; i < trackPoints.length; i++) {
      if (i > 0) {
        totalDistance += _haversine(
          trackPoints[i - 1].latitude,
          trackPoints[i - 1].longitude,
          trackPoints[i].latitude,
          trackPoints[i].longitude,
        );
      }
      final alt = trackPoints[i].altitude;
      if (alt != null) {
        maxAlt = maxAlt == null ? alt : max(maxAlt, alt);
        minAlt = minAlt == null ? alt : min(minAlt, alt);
      }
    }

    final avgSpeed = durationSeconds > 0 ? totalDistance / durationSeconds : 0.0;

    // Detect activity type from name or use default
    String activityType = defaultType;
    final name = gpx.trks.isNotEmpty ? gpx.trks.first.name?.toLowerCase() ?? '' : '';
    if (name.contains('hik') || name.contains('walk') || name.contains('camin')) {
      activityType = 'hiking';
    } else if (name.contains('run') || name.contains('corr') || name.contains('carrer')) {
      activityType = 'running';
    }

    // Create activity record
    final activityId = 'import_${startTime.millisecondsSinceEpoch}';
    final activity = ActivityRecord(
      id: activityId,
      type: activityType,
      title: gpx.trks.isNotEmpty ? gpx.trks.first.name : null,
      description: 'Importado desde GPX',
      startTime: startTime,
      endTime: endTime,
      durationSeconds: durationSeconds,
      distanceMeters: totalDistance,
      avgSpeed: avgSpeed,
      maxAltitude: maxAlt,
      minAltitude: minAlt,
      pointsCount: trackPoints.length,
      avgCadence: null,
      perceivedEffort: null,
      includeInStats: includeInStats,
      isFavorite: false,
    );

    // Calculate splits
    final splits = _calculateSplits(trackPoints);

    // Save to database
    await _db.saveActivity(activity, trackPoints, splits: splits);

    // Check for personal records
    final newRecords = await _db.checkAndSaveRecords(activityId, trackPoints, startTime);

    return newRecords;
  }

  List<SplitRecord> _calculateSplits(List<TrackPoint> points) {
    if (points.length < 2) return [];

    final splits = <SplitRecord>[];
    double accumulatedDistance = 0;
    int currentKm = 1;
    DateTime? kmStartTime = points.first.timestamp;

    for (int i = 1; i < points.length; i++) {
      final dist = _haversine(
        points[i - 1].latitude,
        points[i - 1].longitude,
        points[i].latitude,
        points[i].longitude,
      );
      accumulatedDistance += dist;

      if (accumulatedDistance >= currentKm * 1000) {
        final splitTime = points[i].timestamp.difference(kmStartTime!).inSeconds;
        splits.add(SplitRecord(kmNumber: currentKm, timeSeconds: splitTime));
        currentKm++;
        kmStartTime = points[i].timestamp;
      }
    }

    return splits;
  }

  double _haversine(double lat1, double lon1, double lat2, double lon2) {
    const r = 6371000.0;
    final dLat = _toRad(lat2 - lat1);
    final dLon = _toRad(lon2 - lon1);
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_toRad(lat1)) * cos(_toRad(lat2)) * sin(dLon / 2) * sin(dLon / 2);
    return r * 2 * atan2(sqrt(a), sqrt(1 - a));
  }

  double _toRad(double deg) => deg * pi / 180;
}
