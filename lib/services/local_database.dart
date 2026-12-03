import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/saved_location.dart';
import 'gpx.dart';

/// SQLite local storage for PinLab. Single file, on-device only, no server.
///
/// Tables (schema v1, file `pinlab.db` under `getDatabasesPath()`):
/// - `favorites`: named test locations the user saved.
/// - `routes` + `route_points`: named GPX / coordinate routes
///   (points are ordered by `seq`; deleting a route deletes its points).
/// - `history`: every successful test-location session, with an optional
///   end time filled in when the user restores their real location.
///
/// The free daily quota (3/day) deliberately stays in
/// `QuotaService` / SharedPreferences: it is two counters, not a record
/// the user browses, and moving it would change existing behaviour.
///
/// For unit tests, construct with an ffi factory and an in-memory path:
/// `LocalDatabase(factory: databaseFactoryFfi, dbPath: inMemoryDatabasePath)`.
class LocalDatabase {
  LocalDatabase({DatabaseFactory? factory, String? dbPath})
      : _factory = factory ?? databaseFactory,
        _dbPathOverride = dbPath;

  static final LocalDatabase instance = LocalDatabase();

  final DatabaseFactory _factory;
  final String? _dbPathOverride;
  Database? _db;

  Future<Database> get database async {
    final existing = _db;
    if (existing != null) return existing;
    final path = _dbPathOverride ?? p.join(await getDatabasesPath(), 'pinlab.db');
    final db = await _factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onConfigure: (db) async =>
            db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE favorites(
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              name TEXT NOT NULL,
              latitude REAL NOT NULL,
              longitude REAL NOT NULL,
              created_at INTEGER NOT NULL
            )''');
          await db.execute('''
            CREATE TABLE routes(
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              name TEXT NOT NULL,
              created_at INTEGER NOT NULL
            )''');
          await db.execute('''
            CREATE TABLE route_points(
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              route_id INTEGER NOT NULL REFERENCES routes(id) ON DELETE CASCADE,
              seq INTEGER NOT NULL,
              latitude REAL NOT NULL,
              longitude REAL NOT NULL
            )''');
          await db.execute('''
            CREATE TABLE history(
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              latitude REAL NOT NULL,
              longitude REAL NOT NULL,
              started_at INTEGER NOT NULL,
              ended_at INTEGER
            )''');
        },
      ),
    );
    _db = db;
    return db;
  }

  @visibleForTesting
  Future<void> close() async {
    await _db?.close();
    _db = null;
  }

  // -- Favorites -----------------------------------------------------------

  Future<int> addFavorite(SavedLocation loc) async {
    final db = await database;
    return db.insert('favorites', loc.toRow());
  }

  Future<List<SavedLocation>> listFavorites() async {
    final db = await database;
    final rows = await db.query('favorites', orderBy: 'created_at DESC, id DESC');
    return rows.map(SavedLocation.fromRow).toList();
  }

  Future<int> deleteFavorite(int id) async {
    final db = await database;
    return db.delete('favorites', where: 'id = ?', whereArgs: [id]);
  }

  // -- Routes --------------------------------------------------------------

  Future<int> addRoute(String name, List<GpxPoint> points) async {
    final db = await database;
    final now = DateTime.now().millisecondsSinceEpoch;
    return db.transaction((txn) async {
      final routeId = await txn.insert('routes', {
        'name': name,
        'created_at': now,
      });
      for (var i = 0; i < points.length; i++) {
        await txn.insert('route_points', {
          'route_id': routeId,
          'seq': i,
          'latitude': points[i].lat,
          'longitude': points[i].lon,
        });
      }
      return routeId;
    });
  }

  Future<List<SavedRoute>> listRoutes() async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT r.id, r.name, r.created_at,
             (SELECT COUNT(*) FROM route_points WHERE route_id = r.id) AS point_count
      FROM routes r ORDER BY r.created_at DESC, r.id DESC
    ''');
    return rows.map(SavedRoute.fromRow).toList();
  }

  Future<List<GpxPoint>> routePoints(int routeId) async {
    final db = await database;
    final rows = await db.query(
      'route_points',
      where: 'route_id = ?',
      whereArgs: [routeId],
      orderBy: 'seq ASC',
    );
    return rows
        .map((r) => GpxPoint(
              (r['latitude'] as num).toDouble(),
              (r['longitude'] as num).toDouble(),
            ))
        .toList();
  }

  Future<int> deleteRoute(int id) async {
    final db = await database;
    return db.delete('routes', where: 'id = ?', whereArgs: [id]);
  }

  // -- History -------------------------------------------------------------

  /// Logs a successful test-location start. Returns the row id so the
  /// caller can close it with [endHistoryEntry] on restore.
  Future<int> logHistory(double lat, double lon) async {
    final db = await database;
    return db.insert('history', {
      'latitude': lat,
      'longitude': lon,
      'started_at': DateTime.now().millisecondsSinceEpoch,
      'ended_at': null,
    });
  }

  Future<int> endHistoryEntry(int id) async {
    final db = await database;
    return db.update(
      'history',
      {'ended_at': DateTime.now().millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<List<TestHistoryEntry>> listHistory({int limit = 100}) async {
    final db = await database;
    final rows = await db.query(
      'history',
      orderBy: 'started_at DESC, id DESC',
      limit: limit,
    );
    return rows.map(TestHistoryEntry.fromRow).toList();
  }

  Future<int> clearHistory() async {
    final db = await database;
    return db.delete('history');
  }
}
