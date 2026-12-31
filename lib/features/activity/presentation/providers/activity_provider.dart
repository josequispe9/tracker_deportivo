import 'dart:async';
import 'dart:math';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tracker_deportivo/data/services/location_service.dart';
import 'package:tracker_deportivo/data/services/database_service.dart';
import 'package:tracker_deportivo/data/services/cadence_service.dart';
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
  final double? smoothedSpeed; // Promedio móvil de velocidad
  final double? currentAltitude;
  final double? accuracy;
  final String? errorMessage;
  final List<Split> splits;
  final double lastSplitDistance;
  final bool isAutoPaused;
  final bool autoPauseEnabled;
  final List<double> recentSpeeds; // Buffer para promedio móvil
  final int cadence; // Pasos por minuto actual
  final List<int> cadenceReadings; // Todas las lecturas para promedio

  ActivityState({
    this.status = ActivityStatus.idle,
    this.activityType = 'running',
    this.trackPoints = const [],
    this.duration = Duration.zero,
    this.distanceMeters = 0,
    this.currentSpeed,
    this.smoothedSpeed,
    this.currentAltitude,
    this.accuracy,
    this.errorMessage,
    this.splits = const [],
    this.lastSplitDistance = 0,
    this.isAutoPaused = false,
    this.autoPauseEnabled = true,
    this.recentSpeeds = const [],
    this.cadence = 0,
    this.cadenceReadings = const [],
  });

  // Pace actual suavizado en min/km (basado en velocidad promediada)
  String get currentPace {
    final speed = smoothedSpeed ?? currentSpeed;
    if (speed == null || speed < 0.3) return '--:--'; // < 1 km/h
    final paceMinutes = 1000 / 60 / speed; // min/km
    final mins = paceMinutes.floor();
    final secs = ((paceMinutes - mins) * 60).round();
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  // Pace actual en min/km
  double? get paceMinPerKm {
    if (distanceMeters < 10 || duration.inSeconds < 1) return null;
    return (duration.inMinutes) / (distanceMeters / 1000);
  }

  // Predicciones de tiempo basadas en pace actual
  String get predicted5K => _predictTime(5000);
  String get predicted10K => _predictTime(10000);
  String get predictedHalfMarathon => _predictTime(21097);
  String get predictedMarathon => _predictTime(42195);

  String _predictTime(double meters) {
    if (distanceMeters < 500 || duration.inSeconds < 60) return '--:--';
    final paceSecondsPerMeter = duration.inSeconds / distanceMeters;
    final predictedSeconds = (paceSecondsPerMeter * meters).round();
    final hours = predictedSeconds ~/ 3600;
    final minutes = (predictedSeconds % 3600) ~/ 60;
    final secs = predictedSeconds % 60;
    if (hours > 0) {
      return '${hours}h${minutes.toString().padLeft(2, '0')}m';
    }
    return '${minutes}:${secs.toString().padLeft(2, '0')}';
  }

  ActivityState copyWith({
    ActivityStatus? status,
    String? activityType,
    List<TrackPoint>? trackPoints,
    Duration? duration,
    double? distanceMeters,
    double? currentSpeed,
    double? smoothedSpeed,
    double? currentAltitude,
    double? accuracy,
    String? errorMessage,
    List<Split>? splits,
    double? lastSplitDistance,
    bool? isAutoPaused,
    bool? autoPauseEnabled,
    List<double>? recentSpeeds,
    int? cadence,
    List<int>? cadenceReadings,
  }) {
    return ActivityState(
      status: status ?? this.status,
      activityType: activityType ?? this.activityType,
      trackPoints: trackPoints ?? this.trackPoints,
      duration: duration ?? this.duration,
      distanceMeters: distanceMeters ?? this.distanceMeters,
      currentSpeed: currentSpeed ?? this.currentSpeed,
      smoothedSpeed: smoothedSpeed ?? this.smoothedSpeed,
      currentAltitude: currentAltitude ?? this.currentAltitude,
      accuracy: accuracy ?? this.accuracy,
      errorMessage: errorMessage,
      splits: splits ?? this.splits,
      lastSplitDistance: lastSplitDistance ?? this.lastSplitDistance,
      isAutoPaused: isAutoPaused ?? this.isAutoPaused,
      autoPauseEnabled: autoPauseEnabled ?? this.autoPauseEnabled,
      recentSpeeds: recentSpeeds ?? this.recentSpeeds,
      cadence: cadence ?? this.cadence,
      cadenceReadings: cadenceReadings ?? this.cadenceReadings,
    );
  }

  int get currentKm => (distanceMeters / 1000).floor();

  double get currentKmProgress => (distanceMeters % 1000) / 1000;

  double get distanceKm => distanceMeters / 1000;

  String get formattedDistance {
    return distanceKm.toStringAsFixed(2);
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
  final CadenceService _cadenceService;
  StreamSubscription<TrackPoint>? _trackSubscription;
  StreamSubscription<int>? _cadenceSubscription;
  Timer? _durationTimer;
  DateTime? _startTime;
  Duration _pausedDuration = Duration.zero;
  DateTime? _pauseStartTime;
  DateTime? _autoPauseStartTime;
  String? _currentActivityId;

  ActivityNotifier(this._locationService, this._databaseService, this._cadenceService) : super(ActivityState());

  String? get currentActivityId => _currentActivityId;
  DateTime? get startTime => _startTime;
  bool get isPaused => state.status == ActivityStatus.paused;

  Future<void> saveSessionState() async {
    if (state.status != ActivityStatus.recording && state.status != ActivityStatus.paused) return;
    if (_startTime == null || _currentActivityId == null) return;

    await _databaseService.saveActiveSession(
      activityId: _currentActivityId!,
      activityType: state.activityType,
      startTime: _startTime!,
      durationSeconds: state.duration.inSeconds,
      distanceMeters: state.distanceMeters,
      isPaused: state.status == ActivityStatus.paused,
      trackPoints: state.trackPoints,
    );
  }

  Future<bool> restoreSession() async {
    final session = await _databaseService.getActiveSession();
    if (session == null) return false;

    _currentActivityId = session['activityId'];
    _startTime = session['startTime'];
    final trackPoints = session['trackPoints'] as List<TrackPoint>;
    final durationSeconds = session['durationSeconds'] as int;
    final distanceMeters = session['distanceMeters'] as double;
    final isPaused = session['isPaused'] as bool;

    state = state.copyWith(
      status: isPaused ? ActivityStatus.paused : ActivityStatus.recording,
      activityType: session['activityType'],
      trackPoints: trackPoints,
      duration: Duration(seconds: durationSeconds),
      distanceMeters: distanceMeters,
    );

    if (!isPaused) {
      // Restart tracking
      await _locationService.startTracking(activityType: state.activityType);
      _cadenceService.startTracking();
      _startDurationTimer();
      _setupTrackSubscription();
    }

    return true;
  }

  void _setupTrackSubscription() {
    _trackSubscription?.cancel();
    _cadenceSubscription?.cancel();

    _cadenceSubscription = _cadenceService.cadenceStream.listen((cadence) {
      if (cadence > 0) {
        final newReadings = [...state.cadenceReadings, cadence];
        state = state.copyWith(cadence: cadence, cadenceReadings: newReadings);
      }
    });

    _trackSubscription = _locationService.positionStream.listen(
      (point) => _handleNewPoint(point),
      onError: (error) => state = state.copyWith(errorMessage: error.toString()),
    );
  }

  void _startDurationTimer() {
    _durationTimer?.cancel();
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_startTime != null && state.status == ActivityStatus.recording && !state.isAutoPaused) {
        final totalElapsed = DateTime.now().difference(_startTime!);
        final effectiveDuration = totalElapsed - _pausedDuration;
        state = state.copyWith(duration: effectiveDuration);
      }
    });
  }

  void _handleNewPoint(TrackPoint point) {
    final newPoints = [...state.trackPoints, point];
    final newDistance = _calculateTotalDistance(newPoints);

    // Check for new km split
    final previousKm = (state.distanceMeters / 1000).floor();
    final currentKm = (newDistance / 1000).floor();

    List<Split> newSplits = [...state.splits];
    double newLastSplitDistance = state.lastSplitDistance;

    // Handle all km splits, including any that may have been skipped
    if (currentKm > previousKm && currentKm > 0) {
      final splitTime = state.duration;
      final previousSplitTime = newSplits.isNotEmpty
          ? newSplits.map((s) => s.time).reduce((a, b) => a + b)
          : Duration.zero;
      final totalTimeForNewKms = splitTime - previousSplitTime;
      final kmsToAdd = currentKm - previousKm;

      // Distribute time evenly across any skipped kms
      final timePerKm = totalTimeForNewKms ~/ kmsToAdd;

      for (int km = previousKm + 1; km <= currentKm; km++) {
        final isLastKm = km == currentKm;
        final kmTime = isLastKm
            ? totalTimeForNewKms - Duration(seconds: timePerKm.inSeconds * (kmsToAdd - 1))
            : timePerKm;

        newSplits.add(Split(
          kmNumber: km,
          time: kmTime,
        ));
      }
      newLastSplitDistance = currentKm * 1000.0;
    }

    // Auto-pause logic
    bool newAutoPaused = state.isAutoPaused;
    if (state.autoPauseEnabled && point.speed != null) {
      if (!state.isAutoPaused && point.speed! < 0.5) {
        newAutoPaused = true;
        _autoPauseStartTime ??= DateTime.now();
      } else if (state.isAutoPaused && point.speed! > 1.0) {
        newAutoPaused = false;
        if (_autoPauseStartTime != null) {
          _pausedDuration += DateTime.now().difference(_autoPauseStartTime!);
          _autoPauseStartTime = null;
        }
      }
    }

    // Smooth speed calculation
    final newRecentSpeeds = [...state.recentSpeeds];
    final maxSpeed = state.activityType == 'running' ? 7.0
                   : state.activityType == 'hiking' ? 3.0
                   : 5.0;

    final speed = point.speed;
    final accuracy = point.accuracy ?? 50.0;

    if (speed != null && speed > 0.3 && speed < maxSpeed && accuracy < 25) {
      newRecentSpeeds.add(speed);
      if (newRecentSpeeds.length > 15) {
        newRecentSpeeds.removeAt(0);
      }
    }

    final smoothed = newRecentSpeeds.isNotEmpty
        ? newRecentSpeeds.reduce((a, b) => a + b) / newRecentSpeeds.length
        : state.smoothedSpeed;

    state = state.copyWith(
      trackPoints: newPoints,
      distanceMeters: newDistance,
      currentSpeed: point.speed,
      smoothedSpeed: smoothed,
      currentAltitude: point.altitude,
      accuracy: point.accuracy,
      splits: newSplits,
      lastSplitDistance: newLastSplitDistance,
      isAutoPaused: newAutoPaused,
      recentSpeeds: newRecentSpeeds,
    );
  }

  void toggleAutoPause() {
    state = state.copyWith(autoPauseEnabled: !state.autoPauseEnabled);
  }

  Future<void> startActivity(String type) async {
    try {
      // Clear any previous session
      await _databaseService.clearActiveSession();

      _currentActivityId = const Uuid().v4();
      _startTime = DateTime.now();
      _pausedDuration = Duration.zero;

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
      _cadenceService.startTracking();

      // Escuchar cadencia
      _cadenceSubscription = _cadenceService.cadenceStream.listen((cadence) {
        if (cadence > 0) {
          final newReadings = [...state.cadenceReadings, cadence];
          state = state.copyWith(cadence: cadence, cadenceReadings: newReadings);
        }
      });

      _trackSubscription = _locationService.positionStream.listen(
        _handleNewPoint,
        onError: (error) => state = state.copyWith(errorMessage: error.toString()),
      );

      _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (state.status == ActivityStatus.recording && _startTime != null && !state.isAutoPaused) {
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
    _cadenceService.stopTracking();
    state = state.copyWith(status: ActivityStatus.paused);
  }

  Future<void> resumeActivity() async {
    if (state.status != ActivityStatus.paused) return;

    if (_pauseStartTime != null) {
      _pausedDuration += DateTime.now().difference(_pauseStartTime!);
      _pauseStartTime = null;
    }

    await _locationService.startTracking(activityType: state.activityType);
    _cadenceService.startTracking();

    _trackSubscription = _locationService.positionStream.listen(
      (point) {
        final newPoints = [...state.trackPoints, point];
        final newDistance = _calculateTotalDistance(newPoints);

        // Calcular velocidad suavizada con filtrado de outliers
        final newRecentSpeeds = [...state.recentSpeeds];
        final maxSpeed = state.activityType == 'running' ? 7.0
                       : state.activityType == 'hiking' ? 3.0
                       : 5.0;
        final speed = point.speed;
        final accuracy = point.accuracy ?? 50.0;

        if (speed != null && speed > 0.3 && speed < maxSpeed && accuracy < 25) {
          newRecentSpeeds.add(speed);
          if (newRecentSpeeds.length > 15) {
            newRecentSpeeds.removeAt(0);
          }
        }
        final smoothed = newRecentSpeeds.isNotEmpty
            ? newRecentSpeeds.reduce((a, b) => a + b) / newRecentSpeeds.length
            : state.smoothedSpeed;

        state = state.copyWith(
          trackPoints: newPoints,
          distanceMeters: newDistance,
          currentSpeed: point.speed,
          smoothedSpeed: smoothed,
          currentAltitude: point.altitude,
          accuracy: point.accuracy,
          recentSpeeds: newRecentSpeeds,
        );
      },
    );

    state = state.copyWith(status: ActivityStatus.recording);
  }

  Future<void> stopActivity() async {
    await _locationService.stopTracking();
    _cadenceService.stopTracking();
    _trackSubscription?.cancel();
    _cadenceSubscription?.cancel();
    _durationTimer?.cancel();
    state = state.copyWith(status: ActivityStatus.completed);
  }

  Future<void> resetActivity() async {
    await _locationService.stopTracking();
    _cadenceService.stopTracking();
    _trackSubscription?.cancel();
    _cadenceSubscription?.cancel();
    _durationTimer?.cancel();
    _startTime = null;
    _pausedDuration = Duration.zero;
    _pauseStartTime = null;
    _autoPauseStartTime = null;
    state = ActivityState();
  }

  Future<bool> saveActivity({String? title, String? description, int? perceivedEffort, bool includeInStats = true}) async {
    if (state.trackPoints.isEmpty) return false;

    try {
      final altitudes = state.trackPoints
          .where((p) => p.altitude != null)
          .map((p) => p.altitude!)
          .toList();

      // Calcular cadencia promedio
      int? avgCadence;
      if (state.cadenceReadings.isNotEmpty) {
        final sum = state.cadenceReadings.reduce((a, b) => a + b);
        avgCadence = (sum / state.cadenceReadings.length).round();
      }

      final activity = ActivityRecord(
        id: const Uuid().v4(),
        type: state.activityType,
        title: title,
        description: description,
        startTime: state.trackPoints.first.timestamp,
        endTime: state.trackPoints.last.timestamp,
        durationSeconds: state.duration.inSeconds,
        distanceMeters: state.distanceMeters,
        avgSpeed: state.distanceMeters / state.duration.inSeconds,
        maxAltitude: altitudes.isNotEmpty ? altitudes.reduce(max) : null,
        minAltitude: altitudes.isNotEmpty ? altitudes.reduce(min) : null,
        pointsCount: state.trackPoints.length,
        avgCadence: avgCadence,
        perceivedEffort: perceivedEffort,
        includeInStats: includeInStats,
      );

      final splits = state.splits.map((s) => SplitRecord(
        kmNumber: s.kmNumber,
        timeSeconds: s.time.inSeconds,
      )).toList();

      await _databaseService.saveActivity(activity, state.trackPoints, splits: splits);

      // Check for personal records
      await _databaseService.checkAndSaveRecords(activity.id, state.trackPoints, activity.startTime);

      // Clear active session since activity is saved
      await _databaseService.clearActiveSession();
      _currentActivityId = null;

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
  final cadenceService = ref.watch(cadenceServiceProvider);
  return ActivityNotifier(locationService, databaseService, cadenceService);
});

// Provider to trigger history refresh - increment to refresh
final historyRefreshProvider = StateProvider<int>((ref) => 0);
