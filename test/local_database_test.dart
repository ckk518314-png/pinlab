import 'package:flutter_test/flutter_test.dart';
import 'package:pinlab/models/saved_location.dart';
import 'package:pinlab/services/gpx.dart';
import 'package:pinlab/services/local_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  late LocalDatabase db;

  setUp(() async {
    db = LocalDatabase(
      factory: databaseFactoryFfi,
      dbPath: inMemoryDatabasePath,
    );
  });

  tearDown(() async => db.close());

  test('favorites: add, list newest first, delete', () async {
    final first = await db.addFavorite(SavedLocation(
      name: 'Shanghai',
      lat: 31.2304,
      lon: 121.4737,
      createdAt: DateTime(2026, 12, 4, 7, 0),
    ));
    await db.addFavorite(SavedLocation(
      name: 'Beijing',
      lat: 39.9042,
      lon: 116.4074,
      createdAt: DateTime(2026, 12, 4, 7, 1),
    ));

    final list = await db.listFavorites();
    expect(list.length, 2);
    expect(list.first.name, 'Beijing');
    expect(list.last.lat, 31.2304);

    await db.deleteFavorite(first);
    expect((await db.listFavorites()).length, 1);
  });

  test('routes: add with ordered points, list with count, delete cascades',
      () async {
    final routeId = await db.addRoute('River walk', const [
      GpxPoint(31.2304, 121.4737),
      GpxPoint(31.2305, 121.4738),
      GpxPoint(31.2306, 121.4739),
    ]);

    final routes = await db.listRoutes();
    expect(routes.length, 1);
    expect(routes.first.pointCount, 3);

    final points = await db.routePoints(routeId);
    expect(points.length, 3);
    expect(points[1].lat, 31.2305);
    expect(points[2].lon, 121.4739);

    await db.deleteRoute(routeId);
    expect(await db.listRoutes(), isEmpty);
    expect(await db.routePoints(routeId), isEmpty);
  });

  test('history: log, close on restore, list newest first, clear', () async {
    final id = await db.logHistory(31.2304, 121.4737);
    await db.logHistory(39.9042, 116.4074);
    await db.endHistoryEntry(id);

    final list = await db.listHistory();
    expect(list.length, 2);
    expect(list.last.endedAt, isNotNull);
    expect(list.first.lat, 39.9042);
    expect(list.first.endedAt, isNull);

    await db.clearHistory();
    expect(await db.listHistory(), isEmpty);
  });
}
