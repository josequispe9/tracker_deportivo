import 'dart:async';
import 'package:flutter_background_geolocation/flutter_background_geolocation.dart' as bg;

class TrackPoint {
  final String id;
  final double latitude;
  final double longitude;
  final double? altitude;
  final double? speed;
  final double? accuracy;
  final double? heading;
  final DateTime timestamp;
  final int sequence;

  TrackPoint({
    required this.id,
    required this.latitude,
    required this.longitude,
    this.altitude,
    this.speed,
    this.accuracy,
    this.heading,
    required this.timestamp,
    required this.sequence,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'latitude': latitude,
    'longitude': longitude,
    'altitude': altitude,
    'speed': speed,
    'accuracy': accuracy,
    'heading': heading,
    'timestamp': timestamp.toIso8601String(),
    'sequence': sequence,
  };
}

class LocationService {
  final _positionController = StreamController<TrackPoint>.broadcast();
  int _sequence = 0;
  bool _isTracking = false;

  Stream<TrackPoint> get positionStream => _positionController.stream;
  bool get isTracking => _isTracking;

  Future<bool> checkPermissions() async {
    final status = await bg.BackgroundGeolocation.requestPermission();
    return status == bg.ProviderChangeEvent.AUTHORIZATION_STATUS_ALWAYS ||
           status == bg.ProviderChangeEvent.AUTHORIZATION_STATUS_WHEN_IN_USE;
  }

  Future<bg.Location?> getCurrentPosition() async {
    try {
      return await bg.BackgroundGeolocation.getCurrentPosition(
        samples: 1,
        persist: false,
      );
    } catch (e) {
      return null;
    }
  }

  Future<void> startTracking({String activityType = 'running'}) async {
    _sequence = 0;
    _isTracking = true;

    // Configure based on activity type
    final config = _getConfigForActivity(activityType);

    // Listen to location updates
    bg.BackgroundGeolocation.onLocation((bg.Location location) {
      if (!_isTracking) return;

      _sequence++;
      final trackPoint = TrackPoint(
        id: '${DateTime.now().millisecondsSinceEpoch}_$_sequence',
        latitude: location.coords.latitude,
        longitude: location.coords.longitude,
        altitude: location.coords.altitude,
        speed: location.coords.speed,
        accuracy: location.coords.accuracy,
        heading: location.coords.heading,
        timestamp: DateTime.parse(location.timestamp),
        sequence: _sequence,
      );
      _positionController.add(trackPoint);
    });

    // Configure and start
    await bg.BackgroundGeolocation.ready(config);
    await bg.BackgroundGeolocation.start();
  }

  bg.Config _getConfigForActivity(String activityType) {
    int distanceFilter;
    switch (activityType) {
      case 'running':
        distanceFilter = 5;
        break;
      case 'hiking':
      case 'trekking':
        distanceFilter = 10;
        break;
      default:
        distanceFilter = 8;
    }

    return bg.Config(
      // GPS settings
      desiredAccuracy: bg.Config.DESIRED_ACCURACY_HIGH,
      distanceFilter: distanceFilter.toDouble(),
      stopOnTerminate: false,
      startOnBoot: false,

      // Background settings
      enableHeadless: true,
      foregroundService: true,

      // Notification settings (shown when tracking in background)
      notification: bg.Notification(
        title: 'Tracker Deportivo',
        text: 'Registrando actividad...',
        channelName: 'Tracking',
        smallIcon: 'drawable/ic_launcher',
        priority: bg.Config.NOTIFICATION_PRIORITY_HIGH,
        sticky: true,
      ),

      // Debug (disable in production)
      debug: false,
      logLevel: bg.Config.LOG_LEVEL_OFF,
    );
  }

  Future<void> stopTracking() async {
    _isTracking = false;
    await bg.BackgroundGeolocation.stop();
    bg.BackgroundGeolocation.removeListeners();
  }

  void dispose() {
    stopTracking();
    _positionController.close();
  }
}
