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

class PersonalRecord {
  final int id;
  final int distanceMeters;
  final int timeSeconds;
  final String activityId;
  final DateTime achievedAt;

  PersonalRecord({
    required this.id,
    required this.distanceMeters,
    required this.timeSeconds,
    required this.activityId,
    required this.achievedAt,
  });

  String get formattedTime {
    final hours = timeSeconds ~/ 3600;
    final mins = (timeSeconds % 3600) ~/ 60;
    final secs = timeSeconds % 60;
    if (hours > 0) {
      return '$hours:${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
    }
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  String get formattedDistance {
    if (distanceMeters >= 1000) {
      final km = distanceMeters / 1000;
      if (distanceMeters == 21097) return '21.1K';
      if (distanceMeters == 42195) return '42.2K';
      return '${km.toStringAsFixed(km == km.roundToDouble() ? 0 : 1)}K';
    }
    return '${distanceMeters}m';
  }

  static const distances = [100, 400, 1000, 2000, 5000, 10000, 15000, 21097, 30000, 42195];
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
      version: 7,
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

        await db.execute('''
          CREATE TABLE personal_records (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            distance_meters INTEGER NOT NULL,
            time_seconds INTEGER NOT NULL,
            activity_id TEXT NOT NULL,
            achieved_at TEXT NOT NULL,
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
        if (oldVersion < 7) {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS personal_records (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              distance_meters INTEGER NOT NULL,
              time_seconds INTEGER NOT NULL,
              activity_id TEXT NOT NULL,
              achieved_at TEXT NOT NULL,
              FOREIGN KEY (activity_id) REFERENCES activities (id)
            )
          ''');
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
    await db.delete('personal_records', where: 'activity_id = ?', whereArgs: [id]);
    await db.delete('splits', where: 'activity_id = ?', whereArgs: [id]);
    await db.delete('track_points', where: 'activity_id = ?', whereArgs: [id]);
    await db.delete('activities', where: 'id = ?', whereArgs: [id]);
  }

  Future<Map<int, List<PersonalRecord>>> getPersonalRecords() async {
    final db = await database;
    final result = <int, List<PersonalRecord>>{};

    for (final distance in PersonalRecord.distances) {
      final maps = await db.query(
        'personal_records',
        where: 'distance_meters = ?',
        whereArgs: [distance],
        orderBy: 'time_seconds ASC',
        limit: 3,
      );
      result[distance] = maps.map((map) => PersonalRecord(
        id: map['id'] as int,
        distanceMeters: map['distance_meters'] as int,
        timeSeconds: map['time_seconds'] as int,
        activityId: map['activity_id'] as String,
        achievedAt: DateTime.parse(map['achieved_at'] as String),
      )).toList();
    }
    return result;
  }

  Future<List<PersonalRecord>> getRecordsForActivity(String activityId) async {
    final db = await database;
    final maps = await db.query(
      'personal_records',
      where: 'activity_id = ?',
      whereArgs: [activityId],
    );
    return maps.map((map) => PersonalRecord(
      id: map['id'] as int,
      distanceMeters: map['distance_meters'] as int,
      timeSeconds: map['time_seconds'] as int,
      activityId: map['activity_id'] as String,
      achievedAt: DateTime.parse(map['achieved_at'] as String),
    )).toList();
  }

  Future<List<int>> checkAndSaveRecords(String activityId, List<TrackPoint> points, DateTime activityDate) async {
    if (points.length < 2) return [];

    final db = await database;
    final newRecords = <int>[];

    for (final targetDistance in PersonalRecord.distances) {
      final time = _calculateBestTimeForDistance(points, targetDistance);
      if (time == null) continue;

      // Get current records for this distance
      final existing = await db.query(
        'personal_records',
        where: 'distance_meters = ?',
        whereArgs: [targetDistance],
        orderBy: 'time_seconds ASC',
        limit: 3,
      );

      // Check if this is a top 3 time
      bool isRecord = existing.length < 3;
      if (!isRecord && existing.isNotEmpty) {
        final worstTime = existing.last['time_seconds'] as int;
        isRecord = time < worstTime;
      }

      if (isRecord) {
        await db.insert('personal_records', {
          'distance_meters': targetDistance,
          'time_seconds': time,
          'activity_id': activityId,
          'achieved_at': activityDate.toIso8601String(),
        });
        newRecords.add(targetDistance);

        // Keep only top 3
        if (existing.length >= 3) {
          final allRecords = await db.query(
            'personal_records',
            where: 'distance_meters = ?',
            whereArgs: [targetDistance],
            orderBy: 'time_seconds ASC',
          );
          if (allRecords.length > 3) {
            for (int i = 3; i < allRecords.length; i++) {
              await db.delete('personal_records', where: 'id = ?', whereArgs: [allRecords[i]['id']]);
            }
          }
        }
      }
    }
    return newRecords;
  }

  int? _calculateBestTimeForDistance(List<TrackPoint> points, int targetMeters) {
    if (points.length < 2) return null;

    int? bestTime;

    for (int start = 0; start < points.length - 1; start++) {
      double distance = 0;

      for (int end = start + 1; end < points.length; end++) {
        distance += _haversine(points[end - 1], points[end]);

        if (distance >= targetMeters) {
          final time = points[end].timestamp.difference(points[start].timestamp).inSeconds;
          if (bestTime == null || time < bestTime) {
            bestTime = time;
          }
          break;
        }
      }
    }
    return bestTime;
  }

  double _haversine(TrackPoint p1, TrackPoint p2) {
    const r = 6371000.0; // Earth radius in meters
    final dLat = _toRad(p2.latitude - p1.latitude);
    final dLon = _toRad(p2.longitude - p1.longitude);
    final a = _sin(dLat / 2) * _sin(dLat / 2) +
        _cos(_toRad(p1.latitude)) * _cos(_toRad(p2.latitude)) * _sin(dLon / 2) * _sin(dLon / 2);
    return r * 2 * _atan2(_sqrt(a), _sqrt(1 - a));
  }

  double _toRad(double deg) => deg * 3.141592653589793 / 180;
  double _sin(double x) => _taylor(x, true);
  double _cos(double x) => _taylor(x, false);
  double _sqrt(double x) {
    if (x <= 0) return 0;
    double guess = x / 2;
    for (int i = 0; i < 10; i++) {
      guess = (guess + x / guess) / 2;
    }
    return guess;
  }
  double _atan2(double y, double x) {
    if (x > 0) return _atan(y / x);
    if (x < 0 && y >= 0) return _atan(y / x) + 3.141592653589793;
    if (x < 0 && y < 0) return _atan(y / x) - 3.141592653589793;
    if (x == 0 && y > 0) return 3.141592653589793 / 2;
    if (x == 0 && y < 0) return -3.141592653589793 / 2;
    return 0;
  }
  double _atan(double x) {
    double result = 0, term = x;
    for (int n = 0; n < 20; n++) {
      result += (n % 2 == 0 ? 1 : -1) * term / (2 * n + 1);
      term *= x * x;
    }
    return result;
  }
  double _taylor(double x, bool isSin) {
    x = x % (2 * 3.141592653589793);
    double result = isSin ? x : 1, term = isSin ? x : 1;
    for (int n = 1; n < 15; n++) {
      term *= -x * x / ((2 * n + (isSin ? 0 : -1)) * (2 * n + (isSin ? 1 : 0)));
      result += term;
    }
    return result;
  }
}
