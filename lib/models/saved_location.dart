/// On-device records stored in SQLite (`lib/services/local_database.dart`).
/// All coordinates are plain WGS-84 degrees. Times are epoch milliseconds
/// (local time, same convention as the rest of the app).
library;

class SavedLocation {
  final int? id;
  final String name;
  final double lat;
  final double lon;
  final DateTime createdAt;

  const SavedLocation({
    this.id,
    required this.name,
    required this.lat,
    required this.lon,
    required this.createdAt,
  });

  factory SavedLocation.fromRow(Map<String, Object?> row) => SavedLocation(
        id: row['id'] as int?,
        name: row['name'] as String,
        lat: (row['latitude'] as num).toDouble(),
        lon: (row['longitude'] as num).toDouble(),
        createdAt:
            DateTime.fromMillisecondsSinceEpoch(row['created_at'] as int),
      );

  Map<String, Object?> toRow() => {
        'name': name,
        'latitude': lat,
        'longitude': lon,
        'created_at': createdAt.millisecondsSinceEpoch,
      };
}

class SavedRoute {
  final int? id;
  final String name;
  final DateTime createdAt;
  final int pointCount;

  const SavedRoute({
    this.id,
    required this.name,
    required this.createdAt,
    this.pointCount = 0,
  });

  factory SavedRoute.fromRow(Map<String, Object?> row) => SavedRoute(
        id: row['id'] as int?,
        name: row['name'] as String,
        createdAt:
            DateTime.fromMillisecondsSinceEpoch(row['created_at'] as int),
        pointCount: (row['point_count'] as num?)?.toInt() ?? 0,
      );
}

class TestHistoryEntry {
  final int? id;
  final double lat;
  final double lon;
  final DateTime startedAt;
  final DateTime? endedAt;

  const TestHistoryEntry({
    this.id,
    required this.lat,
    required this.lon,
    required this.startedAt,
    this.endedAt,
  });

  factory TestHistoryEntry.fromRow(Map<String, Object?> row) =>
      TestHistoryEntry(
        id: row['id'] as int?,
        lat: (row['latitude'] as num).toDouble(),
        lon: (row['longitude'] as num).toDouble(),
        startedAt:
            DateTime.fromMillisecondsSinceEpoch(row['started_at'] as int),
        endedAt: row['ended_at'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(row['ended_at'] as int),
      );
}
