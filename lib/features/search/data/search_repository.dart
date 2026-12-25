import 'package:sqlite3/sqlite3.dart';

import '../../../core/geo.dart';

class Place {
  const Place(this.name, this.kind, this.subtitle, this.point);
  final String name;
  final String kind;
  final String subtitle;
  final GeoPoint point;
}

const Map<String, String> _abbreviations = {
  'jl': 'jalan', 'jln': 'jalan', 'gg': 'gang', 'rs': 'rumah sakit',
  'ds': 'desa', 'kp': 'kampung', 'perum': 'perumahan',
};

/// Turns free text into a safe FTS5 prefix query, or null when empty.
String? buildFtsQuery(String input) {
  final words = input
      .toLowerCase()
      .split(RegExp(r'[^\p{L}\p{N}]+', unicode: true))
      .where((w) => w.isNotEmpty);
  if (words.isEmpty) return null;
  return words.map((w) {
    final full = _abbreviations[w];
    return full == null ? '"$w"*' : '("$w"* OR "$full")';
  }).join(' AND ');
}

/// Searches the search.sqlite databases of the installed regions.
List<Place> searchPlaces(Iterable<String> databases, String input,
    {GeoPoint? near, int limit = 40}) {
  final query = buildFtsQuery(input);
  if (query == null) return const [];
  final places = <Place>[];
  for (final path in databases) {
    final db = sqlite3.open(path, mode: OpenMode.readOnly);
    try {
      final rows = db.select(
        'SELECT p.name, p.kind, p.subtitle, p.lat, p.lon FROM places_fts '
        'JOIN places p ON p.id = places_fts.rowid '
        'WHERE places_fts MATCH ? ORDER BY bm25(places_fts, 10.0, 1.0) '
        'LIMIT ?',
        [query, limit * 3],
      );
      for (final r in rows) {
        places.add(Place(
          r['name'] as String,
          r['kind'] as String,
          (r['subtitle'] as String?) ?? '',
          GeoPoint(r['lat'] as double, r['lon'] as double),
        ));
      }
    } finally {
      db.close();
    }
  }
  if (near != null) {
    places.sort((a, b) =>
        distanceM(near, a.point).compareTo(distanceM(near, b.point)));
  }
  return places.take(limit).toList();
}
