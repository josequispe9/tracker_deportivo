import 'dart:async';
import 'package:geolocator/geolocator.dart';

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

  Stream<TrackPoint> get positionStream => _positionController.stream;

  Future<bool> checkPermissions() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return false;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return false;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return false;
    }

    return true;
  }

  Future<Position?> getCurrentPosition() async {
    if (!await checkPermissions()) return null;

    return await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
      ),
    );
  }

  Future<void> startTracking({String activityType = 'running'}) async {
    if (!await checkPermissions()) {
      throw Exception('Location permissions not granted');
    }

    _sequence = 0;

    final LocationSettings settings = _getSettingsForActivity(activityType);

    _positionSubscription = Geolocator.getPositionStream(
      locationSettings: settings,
    ).listen(
      (position) {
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
    switch (activityType) {
      case 'running':
        return const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 5,
        );
      case 'hiking':
      case 'trekking':
        return const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 10,
        );
      default:
        return const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 8,
        );
    }
  }

  void stopTracking() {
    _positionSubscription?.cancel();
    _positionSubscription = null;
  }

  void dispose() {
    stopTracking();
    _positionController.close();
  }
}
