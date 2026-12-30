import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:tracker_deportivo/data/services/location_service.dart';

class ActivityRecord {
  final String id;
  final String type;
  final String? title;
  final String? description;
  final DateTime startTime;
  final DateTime endTime;
  final int durationSeconds;
  final double distanceMeters;
  final double? avgSpeed;
  final double? maxAltitude;
  final double? minAltitude;
  final int pointsCount;
  final int? avgCadence;
  final int? perceivedEffort;
  final bool includeInStats;
  final bool isFavorite;

  ActivityRecord({
    required this.id,
    required this.type,
    this.title,
    this.description,
    required this.startTime,
    required this.endTime,
    required this.durationSeconds,
    required this.distanceMeters,
    this.avgSpeed,
    this.maxAltitude,
    this.minAltitude,
    required this.pointsCount,
    this.avgCadence,
    this.perceivedEffort,
    this.includeInStats = true,
    this.isFavorite = false,
  });

  ActivityRecord copyWith({
    String? title,
    String? description,
    int? perceivedEffort,
    bool? includeInStats,
    bool? isFavorite,
  }) => ActivityRecord(
    id: id,
    type: type,
    title: title ?? this.title,
    description: description ?? this.description,
    startTime: startTime,
    endTime: endTime,
    durationSeconds: durationSeconds,
    distanceMeters: distanceMeters,
    avgSpeed: avgSpeed,
    maxAltitude: maxAltitude,
    minAltitude: minAltitude,
    pointsCount: pointsCount,
    avgCadence: avgCadence,
    perceivedEffort: perceivedEffort ?? this.perceivedEffort,
    includeInStats: includeInStats ?? this.includeInStats,
    isFavorite: isFavorite ?? this.isFavorite,
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'type': type,
    'title': title,
    'description': description,
    'start_time': startTime.toIso8601String(),
    'end_time': endTime.toIso8601String(),
    'duration_seconds': durationSeconds,
    'distance_meters': distanceMeters,
    'avg_speed': avgSpeed,
    'max_altitude': maxAltitude,
    'min_altitude': minAltitude,
    'points_count': pointsCount,
    'avg_cadence': avgCadence,
    'perceived_effort': perceivedEffort,
    'include_in_stats': includeInStats ? 1 : 0,
    'is_favorite': isFavorite ? 1 : 0,
  };

  factory ActivityRecord.fromMap(Map<String, dynamic> map) => ActivityRecord(
    id: map['id'],
    type: map['type'],
    title: map['title'],
    description: map['description'],
    startTime: DateTime.parse(map['start_time']),
    endTime: DateTime.parse(map['end_time']),
    durationSeconds: map['duration_seconds'],
    distanceMeters: map['distance_meters'],
    avgSpeed: map['avg_speed'],
    maxAltitude: map['max_altitude'],
    minAltitude: map['min_altitude'],
    pointsCount: map['points_count'],
    avgCadence: map['avg_cadence'],
    perceivedEffort: map['perceived_effort'],
    includeInStats: map['include_in_stats'] == 1 || map['include_in_stats'] == true,
    isFavorite: map['is_favorite'] == 1 || map['is_favorite'] == true,
  );

  String get effortLabel {
    if (perceivedEffort == null) return '';
    switch (perceivedEffort) {
      case 1: return 'Muy fácil';
      case 2: return 'Fácil';
      case 3: return 'Ligero';
      case 4: return 'Moderado';
      case 5: return 'Algo difícil';
      case 6: return 'Difícil';
      case 7: return 'Muy difícil';
      case 8: return 'Intenso';
      case 9: return 'Muy intenso';
      case 10: return 'Máximo';
      default: return '';
    }
  }

  String get formattedDistance => (distanceMeters / 1000).toStringAsFixed(2);

  String get formattedDuration {
    final hours = durationSeconds ~/ 3600;
    final minutes = (durationSeconds % 3600) ~/ 60;
    final secs = durationSeconds % 60;
    if (hours > 0) {
      return '${hours}h ${minutes}m';
    }
    return '${minutes}m ${secs}s';
  }

  String get formattedPace {
    final km = distanceMeters / 1000;
    if (km < 0.01) return '--:--';
    final paceMinutes = (durationSeconds / 60) / km;
    final mins = paceMinutes.floor();
    final secs = ((paceMinutes - mins) * 60).round();
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }
}

class SplitRecord {
  final int kmNumber;
  final int timeSeconds;

  SplitRecord({required this.kmNumber, required this.timeSeconds});

  String get formattedPace {
    final mins = timeSeconds ~/ 60;
    final secs = timeSeconds % 60;
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }
}

class DatabaseService {
  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB();
    return _database!;
  }

  Future<Database> _initDB() async {
    final path = join(await getDatabasesPath(), 'tracker_deportivo.db');
    return await openDatabase(
      path,
      version: 6,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE activities (
            id TEXT PRIMARY KEY,
            type TEXT NOT NULL,
            title TEXT,
            description TEXT,
            start_time TEXT NOT NULL,
            end_time TEXT NOT NULL,
            duration_seconds INTEGER NOT NULL,
            distance_meters REAL NOT NULL,
            avg_speed REAL,
            max_altitude REAL,
            min_altitude REAL,
            points_count INTEGER NOT NULL,
            avg_cadence INTEGER,
            perceived_effort INTEGER,
            include_in_stats INTEGER DEFAULT 1,
            is_favorite INTEGER DEFAULT 0,
            synced INTEGER DEFAULT 0
          )
        ''');

        await db.execute('''
          CREATE TABLE track_points (
            id TEXT PRIMARY KEY,
            activity_id TEXT NOT NULL,
            latitude REAL NOT NULL,
            longitude REAL NOT NULL,
            altitude REAL,
            speed REAL,
            accuracy REAL,
            heading REAL,
            timestamp TEXT NOT NULL,
            sequence INTEGER NOT NULL,
            FOREIGN KEY (activity_id) REFERENCES activities (id)
          )
        ''');

        await db.execute('''
          CREATE TABLE splits (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            activity_id TEXT NOT NULL,
            km_number INTEGER NOT NULL,
            time_seconds INTEGER NOT NULL,
            FOREIGN KEY (activity_id) REFERENCES activities (id)
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS splits (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              activity_id TEXT NOT NULL,
              km_number INTEGER NOT NULL,
              time_seconds INTEGER NOT NULL,
              FOREIGN KEY (activity_id) REFERENCES activities (id)
            )
          ''');
        }
        if (oldVersion < 3) {
          try {
            await db.execute('ALTER TABLE activities ADD COLUMN title TEXT');
          } catch (_) {}
          try {
            await db.execute('ALTER TABLE activities ADD COLUMN description TEXT');
          } catch (_) {}
        }
        if (oldVersion < 4) {
          try {
            await db.execute('ALTER TABLE activities ADD COLUMN avg_cadence INTEGER');
          } catch (_) {}
        }
        if (oldVersion < 5) {
          try {
            await db.execute('ALTER TABLE activities ADD COLUMN perceived_effort INTEGER');
          } catch (_) {}
        }
        if (oldVersion < 6) {
          try {
            await db.execute('ALTER TABLE activities ADD COLUMN include_in_stats INTEGER DEFAULT 1');
          } catch (_) {}
          try {
            await db.execute('ALTER TABLE activities ADD COLUMN is_favorite INTEGER DEFAULT 0');
          } catch (_) {}
        }
      },
    );
  }

  Future<void> updatePerceivedEffort(String activityId, int effort) async {
    final db = await database;
    await db.update(
      'activities',
      {'perceived_effort': effort},
      where: 'id = ?',
      whereArgs: [activityId],
    );
  }

  Future<void> updateIncludeInStats(String activityId, bool include) async {
    final db = await database;
    await db.update(
      'activities',
      {'include_in_stats': include ? 1 : 0},
      where: 'id = ?',
      whereArgs: [activityId],
    );
  }

  Future<void> updateFavorite(String activityId, bool favorite) async {
    final db = await database;
    await db.update(
      'activities',
      {'is_favorite': favorite ? 1 : 0},
      where: 'id = ?',
      whereArgs: [activityId],
    );
  }

  Future<void> saveActivity(ActivityRecord activity, List<TrackPoint> points, {List<SplitRecord>? splits}) async {
    final db = await database;

    await db.insert('activities', activity.toMap());

    for (final point in points) {
      await db.insert('track_points', {
        'id': point.id,
        'activity_id': activity.id,
        'latitude': point.latitude,
        'longitude': point.longitude,
        'altitude': point.altitude,
        'speed': point.speed,
        'accuracy': point.accuracy,
        'heading': point.heading,
        'timestamp': point.timestamp.toIso8601String(),
        'sequence': point.sequence,
      });
    }

    if (splits != null) {
      for (final split in splits) {
        await db.insert('splits', {
          'activity_id': activity.id,
          'km_number': split.kmNumber,
          'time_seconds': split.timeSeconds,
        });
      }
    }
  }

  Future<List<ActivityRecord>> getActivities() async {
    final db = await database;
    final maps = await db.query('activities', orderBy: 'start_time DESC');
    return maps.map((map) => ActivityRecord.fromMap(map)).toList();
  }

  Future<List<TrackPoint>> getTrackPoints(String activityId) async {
    final db = await database;
    final maps = await db.query(
      'track_points',
      where: 'activity_id = ?',
      whereArgs: [activityId],
      orderBy: 'sequence ASC',
    );
    return maps.map((map) => TrackPoint(
      id: map['id'] as String,
      latitude: map['latitude'] as double,
      longitude: map['longitude'] as double,
      altitude: map['altitude'] as double?,
      speed: map['speed'] as double?,
      accuracy: map['accuracy'] as double?,
      heading: map['heading'] as double?,
      timestamp: DateTime.parse(map['timestamp'] as String),
      sequence: map['sequence'] as int,
    )).toList();
  }

  Future<List<SplitRecord>> getSplits(String activityId) async {
    final db = await database;
    final maps = await db.query(
      'splits',
      where: 'activity_id = ?',
      whereArgs: [activityId],
      orderBy: 'km_number ASC',
    );
    return maps.map((map) => SplitRecord(
      kmNumber: map['km_number'] as int,
      timeSeconds: map['time_seconds'] as int,
    )).toList();
  }

  Future<void> deleteActivity(String id) async {
    final db = await database;
    await db.delete('splits', where: 'activity_id = ?', whereArgs: [id]);
    await db.delete('track_points', where: 'activity_id = ?', whereArgs: [id]);
    await db.delete('activities', where: 'id = ?', whereArgs: [id]);
  }
}
