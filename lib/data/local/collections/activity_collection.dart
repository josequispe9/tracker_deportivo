import 'package:isar/isar.dart';

part 'activity_collection.g.dart';

@collection
class ActivityCollection {
  Id id = Isar.autoIncrement;

  @Index(unique: true)
  late String uuid;

  @enumerated
  late ActivityTypeDb type;

  late DateTime startTime;
  DateTime? endTime;

  late int durationSeconds;
  late double distanceMeters;

  double? elevationGain;
  double? elevationLoss;
  double? maxAltitude;
  double? minAltitude;

  String? description;
  String? title;

  @enumerated
  late ActivityStatusDb status;

  @Index()
  late DateTime createdAt;

  DateTime? updatedAt;
}

enum ActivityTypeDb {
  running,
  hiking,
  trekking,
}

enum ActivityStatusDb {
  recording,
  paused,
  completed,
}
