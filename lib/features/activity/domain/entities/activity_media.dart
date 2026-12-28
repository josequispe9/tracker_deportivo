import 'package:freezed_annotation/freezed_annotation.dart';

part 'activity_media.freezed.dart';
part 'activity_media.g.dart';

enum MediaType {
  photo,
  video,
}

@freezed
class ActivityMedia with _$ActivityMedia {
  const ActivityMedia._();

  const factory ActivityMedia({
    required String id,
    required String activityId,
    required MediaType type,
    required String filePath,
    String? thumbnailPath,
    required double latitude,
    required double longitude,
    double? altitude,
    required DateTime capturedAt,
    String? caption,
    int? durationSeconds, // For videos
  }) = _ActivityMedia;

  factory ActivityMedia.fromJson(Map<String, dynamic> json) =>
      _$ActivityMediaFromJson(json);

  bool get isVideo => type == MediaType.video;
  bool get isPhoto => type == MediaType.photo;
}
