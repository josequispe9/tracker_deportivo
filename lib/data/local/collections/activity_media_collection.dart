import 'package:isar/isar.dart';

part 'activity_media_collection.g.dart';

@collection
class ActivityMediaCollection {
  Id id = Isar.autoIncrement;

  late String uuid;

  @Index()
  late String activityUuid;

  @enumerated
  late MediaTypeDb type;

  late String filePath;
  String? thumbnailPath;

  late double latitude;
  late double longitude;
  double? altitude;

  late DateTime capturedAt;
  String? caption;
  int? durationSeconds;
}

enum MediaTypeDb {
  photo,
  video,
}
