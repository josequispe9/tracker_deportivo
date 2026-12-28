import 'package:isar/isar.dart';
import 'package:path_provider/path_provider.dart';
import 'collections/activity_collection.dart';
import 'collections/track_point_collection.dart';
import 'collections/activity_media_collection.dart';

class AppDatabase {
  static late Isar _instance;

  static Isar get instance => _instance;

  static Future<void> initialize() async {
    final dir = await getApplicationDocumentsDirectory();

    _instance = await Isar.open(
      [
        ActivityCollectionSchema,
        TrackPointCollectionSchema,
        ActivityMediaCollectionSchema,
      ],
      directory: dir.path,
      name: 'tracker_deportivo',
    );
  }

  static Future<void> close() async {
    await _instance.close();
  }

  // Activities
  static IsarCollection<ActivityCollection> get activities =>
      _instance.activityCollections;

  // Track Points
  static IsarCollection<TrackPointCollection> get trackPoints =>
      _instance.trackPointCollections;

  // Media
  static IsarCollection<ActivityMediaCollection> get media =>
      _instance.activityMediaCollections;
}
