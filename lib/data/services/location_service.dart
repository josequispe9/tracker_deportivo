import 'dart:async';
import 'package:geolocator/geolocator.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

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
  StreamSubscription<Position>? _positionSubscription;
  final _positionController = StreamController<TrackPoint>.broadcast();
  int _sequence = 0;
  bool _isTracking = false;

  Stream<TrackPoint> get positionStream => _positionController.stream;
  bool get isTracking => _isTracking;

  Future<bool> checkPermissions() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return false;

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return false;
    }

    if (permission == LocationPermission.deniedForever) return false;

    return true;
  }

  Future<Position?> getCurrentPosition() async {
    if (!await checkPermissions()) return null;

    return await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
    );
  }

  Future<void> startTracking({String activityType = 'running'}) async {
    if (!await checkPermissions()) {
      throw Exception('Location permissions not granted');
    }

    _sequence = 0;
    _isTracking = true;

    // Keep screen on during tracking
    await WakelockPlus.enable();

    final settings = _getSettingsForActivity(activityType);

    _positionSubscription = Geolocator.getPositionStream(
      locationSettings: settings,
    ).listen(
      (position) {
        if (!_isTracking) return;

        _sequence++;
        final trackPoint = TrackPoint(
          id: '${DateTime.now().millisecondsSinceEpoch}_$_sequence',
          latitude: position.latitude,
          longitude: position.longitude,
          altitude: position.altitude,
          speed: position.speed,
          accuracy: position.accuracy,
          heading: position.heading,
          timestamp: DateTime.now(),
          sequence: _sequence,
        );
        _positionController.add(trackPoint);
      },
      onError: (error) {
        _positionController.addError(error);
      },
    );
  }

  LocationSettings _getSettingsForActivity(String activityType) {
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

    return AndroidSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: distanceFilter,
      forceLocationManager: false,
      intervalDuration: const Duration(seconds: 1),
      foregroundNotificationConfig: ForegroundNotificationConfig(
        notificationTitle: 'Tracker Deportivo',
        notificationText: 'Registrando actividad...',
        enableWakeLock: true,
        notificationIcon: const AndroidResource(name: 'ic_launcher', defType: 'mipmap'),
      ),
    );
  }

  Future<void> stopTracking() async {
    _isTracking = false;
    _positionSubscription?.cancel();
    _positionSubscription = null;
    await WakelockPlus.disable();
  }

  void dispose() {
    stopTracking();
    _positionController.close();
  }
}
