import 'dart:async';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tracker_deportivo/features/activity/domain/entities/track_point.dart';
import 'package:uuid/uuid.dart';

final locationServiceProvider = Provider<LocationService>((ref) {
  return LocationService();
});

class LocationService {
  final _uuid = const Uuid();
  StreamSubscription<Position>? _positionSubscription;
  final _positionController = StreamController<TrackPoint>.broadcast();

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
      desiredAccuracy: LocationAccuracy.high,
    );
  }

  Future<void> startTracking({
    required String activityType,
  }) async {
    if (!await checkPermissions()) {
      throw Exception('Location permissions not granted');
    }

    // Configure based on activity type
    final LocationSettings settings = _getSettingsForActivity(activityType);

    _positionSubscription = Geolocator.getPositionStream(
      locationSettings: settings,
    ).listen(
      (position) {
        final trackPoint = TrackPoint(
          id: _uuid.v4(),
          latitude: position.latitude,
          longitude: position.longitude,
          altitude: position.altitude,
          speed: position.speed,
          accuracy: position.accuracy,
          heading: position.heading,
          timestamp: DateTime.now(),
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
          distanceFilter: 5, // Update every 5 meters
        );
      case 'hiking':
      case 'trekking':
        return const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 15, // Update every 15 meters (saves battery)
        );
      default:
        return const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 10,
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
