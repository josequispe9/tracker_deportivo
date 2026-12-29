import 'dart:async';
import 'dart:math';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tracker_deportivo/data/services/location_service.dart';
import 'package:tracker_deportivo/data/services/database_service.dart';
import 'package:uuid/uuid.dart';

enum ActivityStatus { idle, recording, paused, completed }

class Split {
  final int kmNumber;
  final Duration time;
  final double? elevationChange;

  Split({
    required this.kmNumber,
    required this.time,
    this.elevationChange,
  });

  String get formattedPace {
    final mins = time.inMinutes;
    final secs = time.inSeconds.remainder(60);
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }
}

class ActivityState {
  final ActivityStatus status;
  final String activityType;
  final List<TrackPoint> trackPoints;
  final Duration duration;
  final double distanceMeters;
  final double? currentSpeed;
  final double? currentAltitude;
  final double? accuracy;
  final String? errorMessage;
  final List<Split> splits;
  final double lastSplitDistance;

  ActivityState({
    this.status = ActivityStatus.idle,
    this.activityType = 'running',
    this.trackPoints = const [],
    this.duration = Duration.zero,
    this.distanceMeters = 0,
    this.currentSpeed,
    this.currentAltitude,
    this.accuracy,
    this.errorMessage,
    this.splits = const [],
    this.lastSplitDistance = 0,
  });

  ActivityState copyWith({
    ActivityStatus? status,
    String? activityType,
    List<TrackPoint>? trackPoints,
    Duration? duration,
    double? distanceMeters,
    double? currentSpeed,
    double? currentAltitude,
    double? accuracy,
    String? errorMessage,
    List<Split>? splits,
    double? lastSplitDistance,
  }) {
    return ActivityState(
      status: status ?? this.status,
      activityType: activityType ?? this.activityType,
      trackPoints: trackPoints ?? this.trackPoints,
      duration: duration ?? this.duration,
      distanceMeters: distanceMeters ?? this.distanceMeters,
      currentSpeed: currentSpeed ?? this.currentSpeed,
      currentAltitude: currentAltitude ?? this.currentAltitude,
      accuracy: accuracy ?? this.accuracy,
      errorMessage: errorMessage,
      splits: splits ?? this.splits,
      lastSplitDistance: lastSplitDistance ?? this.lastSplitDistance,
    );
  }

  int get currentKm => (distanceMeters / 1000).floor();

  double get currentKmProgress => (distanceMeters % 1000) / 1000;

  double get distanceKm => distanceMeters / 1000;

  String get formattedDistance {
    if (distanceKm >= 1) {
      return distanceKm.toStringAsFixed(2);
    }
    return (distanceMeters / 100).toStringAsFixed(0);
  }

  String get formattedDuration {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);

    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  String get formattedPace {
    if (distanceKm < 0.01 || duration.inSeconds < 1) return '--:--';
    final paceMinutes = duration.inMinutes / distanceKm;
    final mins = paceMinutes.floor();
    final secs = ((paceMinutes - mins) * 60).round();
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  String get formattedSpeed {
    if (currentSpeed == null || currentSpeed! < 0.1) return '0.0';
    return (currentSpeed! * 3.6).toStringAsFixed(1); // m/s to km/h
  }
}

class ActivityNotifier extends StateNotifier<ActivityState> {
  final LocationService _locationService;
  final DatabaseService _databaseService;
  StreamSubscription<TrackPoint>? _trackSubscription;
  Timer? _durationTimer;
  DateTime? _startTime;
  Duration _pausedDuration = Duration.zero;
  DateTime? _pauseStartTime;

  ActivityNotifier(this._locationService, this._databaseService) : super(ActivityState());

  Future<void> startActivity(String type) async {
    try {
      state = state.copyWith(
        status: ActivityStatus.recording,
        activityType: type,
        trackPoints: [],
        duration: Duration.zero,
        distanceMeters: 0,
        errorMessage: null,
        splits: [],
        lastSplitDistance: 0,
      );

      await _locationService.startTracking(activityType: type);
      _startTime = DateTime.now();
      _pausedDuration = Duration.zero;

      _trackSubscription = _locationService.positionStream.listen(
        (point) {
          final newPoints = [...state.trackPoints, point];
          final newDistance = _calculateTotalDistance(newPoints);

          // Check for new km split
          final previousKm = (state.distanceMeters / 1000).floor();
          final currentKm = (newDistance / 1000).floor();

          List<Split> newSplits = [...state.splits];
          double newLastSplitDistance = state.lastSplitDistance;

          if (currentKm > previousKm && currentKm > 0) {
            // New km completed!
            final splitTime = state.duration;
            final previousSplitTime = newSplits.isNotEmpty
                ? newSplits.map((s) => s.time).reduce((a, b) => a + b)
                : Duration.zero;
            final thisKmTime = splitTime - previousSplitTime;

            newSplits.add(Split(
              kmNumber: currentKm,
              time: thisKmTime,
            ));
            newLastSplitDistance = currentKm * 1000.0;
          }

          state = state.copyWith(
            trackPoints: newPoints,
            distanceMeters: newDistance,
            currentSpeed: point.speed,
            currentAltitude: point.altitude,
            accuracy: point.accuracy,
            splits: newSplits,
            lastSplitDistance: newLastSplitDistance,
          );
        },
        onError: (error) {
          state = state.copyWith(errorMessage: error.toString());
        },
      );

      _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (state.status == ActivityStatus.recording && _startTime != null) {
          final elapsed = DateTime.now().difference(_startTime!) - _pausedDuration;
          state = state.copyWith(duration: elapsed);
        }
      });
    } catch (e) {
      state = state.copyWith(
        status: ActivityStatus.idle,
        errorMessage: e.toString(),
      );
    }
  }

  Future<void> pauseActivity() async {
    if (state.status != ActivityStatus.recording) return;

    _pauseStartTime = DateTime.now();
    await _locationService.stopTracking();
    state = state.copyWith(status: ActivityStatus.paused);
  }

  Future<void> resumeActivity() async {
    if (state.status != ActivityStatus.paused) return;

    if (_pauseStartTime != null) {
      _pausedDuration += DateTime.now().difference(_pauseStartTime!);
      _pauseStartTime = null;
    }

    await _locationService.startTracking(activityType: state.activityType);

    _trackSubscription = _locationService.positionStream.listen(
      (point) {
        final newPoints = [...state.trackPoints, point];
        final newDistance = _calculateTotalDistance(newPoints);

        state = state.copyWith(
          trackPoints: newPoints,
          distanceMeters: newDistance,
          currentSpeed: point.speed,
          currentAltitude: point.altitude,
          accuracy: point.accuracy,
        );
      },
    );

    state = state.copyWith(status: ActivityStatus.recording);
  }

  Future<void> stopActivity() async {
    await _locationService.stopTracking();
    _trackSubscription?.cancel();
    _durationTimer?.cancel();
    state = state.copyWith(status: ActivityStatus.completed);
  }

  Future<void> resetActivity() async {
    await _locationService.stopTracking();
    _trackSubscription?.cancel();
    _durationTimer?.cancel();
    _startTime = null;
    _pausedDuration = Duration.zero;
    _pauseStartTime = null;
    state = ActivityState();
  }

  Future<bool> saveActivity() async {
    if (state.trackPoints.isEmpty) return false;

    try {
      final altitudes = state.trackPoints
          .where((p) => p.altitude != null)
          .map((p) => p.altitude!)
          .toList();

      final activity = ActivityRecord(
        id: const Uuid().v4(),
        type: state.activityType,
        startTime: state.trackPoints.first.timestamp,
        endTime: state.trackPoints.last.timestamp,
        durationSeconds: state.duration.inSeconds,
        distanceMeters: state.distanceMeters,
        avgSpeed: state.distanceMeters / state.duration.inSeconds,
        maxAltitude: altitudes.isNotEmpty ? altitudes.reduce(max) : null,
        minAltitude: altitudes.isNotEmpty ? altitudes.reduce(min) : null,
        pointsCount: state.trackPoints.length,
      );

      final splits = state.splits.map((s) => SplitRecord(
        kmNumber: s.kmNumber,
        timeSeconds: s.time.inSeconds,
      )).toList();

      await _databaseService.saveActivity(activity, state.trackPoints, splits: splits);
      return true;
    } catch (e) {
      state = state.copyWith(errorMessage: 'Error guardando: $e');
      return false;
    }
  }

  double _calculateTotalDistance(List<TrackPoint> points) {
    if (points.length < 2) return 0;

    double total = 0;
    for (int i = 1; i < points.length; i++) {
      total += _haversineDistance(
        points[i - 1].latitude,
        points[i - 1].longitude,
        points[i].latitude,
        points[i].longitude,
      );
    }
    return total;
  }

  double _haversineDistance(double lat1, double lon1, double lat2, double lon2) {
    const R = 6371000.0; // Earth radius in meters
    final dLat = _toRadians(lat2 - lat1);
    final dLon = _toRadians(lon2 - lon1);
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_toRadians(lat1)) * cos(_toRadians(lat2)) *
        sin(dLon / 2) * sin(dLon / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return R * c;
  }

  double _toRadians(double degrees) => degrees * pi / 180;

  @override
  void dispose() {
    _trackSubscription?.cancel();
    _durationTimer?.cancel();
    _locationService.dispose();
    super.dispose();
  }
}

final locationServiceProvider = Provider<LocationService>((ref) {
  return LocationService();
});

final databaseServiceProvider = Provider<DatabaseService>((ref) {
  return DatabaseService();
});

final activityProvider = StateNotifierProvider<ActivityNotifier, ActivityState>((ref) {
  final locationService = ref.watch(locationServiceProvider);
  final databaseService = ref.watch(databaseServiceProvider);
  return ActivityNotifier(locationService, databaseService);
});
