import 'package:sqlite3/sqlite3.dart';

import '../../../core/geo.dart';

class Favorite {
  const Favorite(this.id, this.name, this.point);
  final int id;
  final String name;
  final GeoPoint point;
}

class Trip {
  const Trip(this.id, this.startedAt, this.endedAt, this.destination,
      this.distanceM, this.completed);
  final int id;
  final DateTime startedAt;
  final DateTime endedAt;
  final String destination;
  final double distanceM;
  final bool completed;
}

/// Favorites, trip summaries and settings. Stays on the device; no location
/// trace is recorded.
class UserDatabase {
  UserDatabase(this._db) {
    _db.execute('''
      CREATE TABLE IF NOT EXISTS favorites(
        id INTEGER PRIMARY KEY, name TEXT NOT NULL,
        lat REAL NOT NULL, lon REAL NOT NULL);
      CREATE TABLE IF NOT EXISTS trips(
        id INTEGER PRIMARY KEY, started_at INTEGER NOT NULL,
        ended_at INTEGER NOT NULL, destination TEXT NOT NULL,
        distance_m REAL NOT NULL, completed INTEGER NOT NULL);
      CREATE TABLE IF NOT EXISTS settings(
        key TEXT PRIMARY KEY, value TEXT NOT NULL);
    ''');
  }

  final Database _db;

  List<Favorite> favorites() => [
        for (final r in _db.select('SELECT * FROM favorites ORDER BY name'))
          Favorite(r['id'] as int, r['name'] as String,
              GeoPoint(r['lat'] as double, r['lon'] as double)),
      ];

  int addFavorite(String name, GeoPoint p) {
    _db.execute('INSERT INTO favorites(name, lat, lon) VALUES(?, ?, ?)',
        [name, p.lat, p.lon]);
    return _db.lastInsertRowId;
  }

  void renameFavorite(int id, String name) =>
      _db.execute('UPDATE favorites SET name = ? WHERE id = ?', [name, id]);

  void removeFavorite(int id) =>
      _db.execute('DELETE FROM favorites WHERE id = ?', [id]);

  List<Trip> trips() => [
        for (final r
            in _db.select('SELECT * FROM trips ORDER BY started_at DESC'))
          Trip(
            r['id'] as int,
            DateTime.fromMillisecondsSinceEpoch(r['started_at'] as int),
            DateTime.fromMillisecondsSinceEpoch(r['ended_at'] as int),
            r['destination'] as String,
            r['distance_m'] as double,
            r['completed'] == 1,
          ),
      ];

  void addTrip(DateTime start, DateTime end, String destination,
          double distance, bool completed) =>
      _db.execute(
          'INSERT INTO trips(started_at, ended_at, destination, distance_m, '
          'completed) VALUES(?, ?, ?, ?, ?)',
          [
            start.millisecondsSinceEpoch,
            end.millisecondsSinceEpoch,
            destination,
            distance,
            completed ? 1 : 0,
          ]);

  void clearTrips() => _db.execute('DELETE FROM trips');

  String? setting(String key) {
    final rows = _db.select('SELECT value FROM settings WHERE key = ?', [key]);
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  void setSetting(String key, String value) => _db.execute(
      'INSERT INTO settings(key, value) VALUES(?, ?) '
      'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
      [key, value]);

  void close() => _db.close();
}
