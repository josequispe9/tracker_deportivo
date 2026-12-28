import 'package:isar/isar.dart';

part 'track_point_collection.g.dart';

@collection
class TrackPointCollection {
  Id id = Isar.autoIncrement;

  late String uuid;

  @Index()
  late String activityUuid;

  late double latitude;
  late double longitude;
  double? altitude;
  double? speed;
  double? accuracy;
  double? heading;

  @Index()
  late DateTime timestamp;
}
