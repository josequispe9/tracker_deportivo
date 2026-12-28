import 'package:freezed_annotation/freezed_annotation.dart';
import 'track_point.dart';
import 'activity_media.dart';

part 'activity.freezed.dart';
part 'activity.g.dart';

enum ActivityType {
  running,
  hiking,
  trekking,
}

enum ActivityStatus {
  recording,
  paused,
  completed,
}

@freezed
class Activity with _$Activity {
  const Activity._();

  const factory Activity({
    required String id,
    required ActivityType type,
    required DateTime startTime,
    DateTime? endTime,
    required Duration duration,
    required double distanceMeters,
    double? elevationGain,
    double? elevationLoss,
    double? maxAltitude,
    double? minAltitude,
    @Default([]) List<TrackPoint> trackPoints,
    @Default([]) List<ActivityMedia> media,
    String? description,
    String? title,
    @Default(ActivityStatus.recording) ActivityStatus status,
  }) = _Activity;

  factory Activity.fromJson(Map<String, dynamic> json) =>
      _$ActivityFromJson(json);

  // Computed properties
  double get distanceKm => distanceMeters / 1000;

  double? get averageSpeed {
    if (duration.inSeconds == 0) return null;
    return distanceMeters / duration.inSeconds; // m/s
  }

  double? get averagePace {
    if (distanceKm == 0) return null;
    return duration.inMinutes / distanceKm; // min/km
  }

  String get formattedPace {
    final pace = averagePace;
    if (pace == null) return '--:--';
    final minutes = pace.floor();
    final seconds = ((pace - minutes) * 60).round();
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  String get formattedDuration {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);

    if (hours > 0) {
      return '$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  String get formattedDistance {
    if (distanceKm >= 1) {
      return '${distanceKm.toStringAsFixed(2)} km';
    }
    return '${distanceMeters.round()} m';
  }
}
