import 'package:freezed_annotation/freezed_annotation.dart';

part 'track_point.freezed.dart';
part 'track_point.g.dart';

@freezed
class TrackPoint with _$TrackPoint {
  const TrackPoint._();

  const factory TrackPoint({
    required String id,
    required double latitude,
    required double longitude,
    double? altitude,
    double? speed,
    double? accuracy,
    double? heading,
    required DateTime timestamp,
  }) = _TrackPoint;

  factory TrackPoint.fromJson(Map<String, dynamic> json) =>
      _$TrackPointFromJson(json);

  // Check if this point has acceptable accuracy
  bool get isAccurate => accuracy != null && accuracy! <= 20.0;

  // Speed in km/h
  double? get speedKmh => speed != null ? speed! * 3.6 : null;
}
