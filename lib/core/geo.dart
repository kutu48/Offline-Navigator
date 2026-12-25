import 'dart:math' as math;

const double _earthRadiusM = 6371008.8;

class GeoPoint {
  const GeoPoint(this.lat, this.lon);
  final double lat;
  final double lon;

  @override
  bool operator ==(Object other) =>
      other is GeoPoint && other.lat == lat && other.lon == lon;
  @override
  int get hashCode => Object.hash(lat, lon);
  @override
  String toString() => '(${lat.toStringAsFixed(6)}, ${lon.toStringAsFixed(6)})';
}

/// [minLon, minLat, maxLon, maxLat], the order used by the package manifest.
class GeoBounds {
  const GeoBounds(this.minLon, this.minLat, this.maxLon, this.maxLat);
  final double minLon, minLat, maxLon, maxLat;

  factory GeoBounds.fromList(List<dynamic> v) {
    if (v.length != 4) throw const FormatException('bounds harus 4 angka');
    final n = v.map((e) => (e as num).toDouble()).toList();
    final ok = n[0] >= -180 && n[0] < n[2] && n[2] <= 180 &&
        n[1] >= -90 && n[1] < n[3] && n[3] <= 90;
    if (!ok) throw const FormatException('bounds tidak valid');
    return GeoBounds(n[0], n[1], n[2], n[3]);
  }

  bool contains(GeoPoint p) =>
      p.lon >= minLon && p.lon <= maxLon && p.lat >= minLat && p.lat <= maxLat;

  GeoPoint get center => GeoPoint((minLat + maxLat) / 2, (minLon + maxLon) / 2);
}

double _rad(double deg) => deg * math.pi / 180;

double distanceM(GeoPoint a, GeoPoint b) {
  final dLat = _rad(b.lat - a.lat), dLon = _rad(b.lon - a.lon);
  final h = math.pow(math.sin(dLat / 2), 2) +
      math.cos(_rad(a.lat)) * math.cos(_rad(b.lat)) *
          math.pow(math.sin(dLon / 2), 2);
  return 2 * _earthRadiusM * math.asin(math.min(1, math.sqrt(h)));
}

/// Initial bearing from [a] to [b], 0..360 clockwise from north.
double bearingDeg(GeoPoint a, GeoPoint b) {
  final dLon = _rad(b.lon - a.lon);
  final y = math.sin(dLon) * math.cos(_rad(b.lat));
  final x = math.cos(_rad(a.lat)) * math.sin(_rad(b.lat)) -
      math.sin(_rad(a.lat)) * math.cos(_rad(b.lat)) * math.cos(dLon);
  return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
}

double angleDiffDeg(double a, double b) {
  final d = (a - b).abs() % 360;
  return d > 180 ? 360 - d : d;
}

class SegmentProjection {
  const SegmentProjection(this.point, this.t, this.distance);
  final GeoPoint point;
  final double t; // 0..1 along the segment
  final double distance; // metres from the input position
}

/// Projects [p] onto segment [a]-[b] using a local flat approximation, which is
/// accurate to well under GPS noise for road segment lengths.
SegmentProjection projectOnSegment(GeoPoint p, GeoPoint a, GeoPoint b) {
  final k = math.cos(_rad(p.lat));
  final ax = (a.lon - p.lon) * k, ay = a.lat - p.lat;
  final bx = (b.lon - p.lon) * k, by = b.lat - p.lat;
  final dx = bx - ax, dy = by - ay;
  final len2 = dx * dx + dy * dy;
  final t = len2 == 0 ? 0.0 : (-(ax * dx + ay * dy) / len2).clamp(0.0, 1.0);
  final q = GeoPoint(a.lat + (b.lat - a.lat) * t, a.lon + (b.lon - a.lon) * t);
  return SegmentProjection(q, t, distanceM(p, q));
}

/// Decodes a Valhalla shape (encoded polyline, precision 6).
List<GeoPoint> decodePolyline6(String encoded) {
  final points = <GeoPoint>[];
  var index = 0, lat = 0, lon = 0;
  int next() {
    var result = 0, shift = 0, b = 0;
    do {
      if (index >= encoded.length) {
        throw const FormatException('polyline terpotong');
      }
      b = encoded.codeUnitAt(index++) - 63;
      result |= (b & 0x1f) << shift;
      shift += 5;
    } while (b >= 0x20);
    return (result & 1) != 0 ? ~(result >> 1) : result >> 1;
  }

  while (index < encoded.length) {
    lat += next();
    lon += next();
    points.add(GeoPoint(lat / 1e6, lon / 1e6));
  }
  return points;
}

String formatDistance(double meters) => meters < 1000
    ? '${(meters / 10).round() * 10} m'
    : '${(meters / 1000).toStringAsFixed(meters < 10000 ? 1 : 0)} km';

String formatDuration(double seconds) {
  final m = (seconds / 60).round();
  return m < 60 ? '$m mnt' : '${m ~/ 60} j ${m % 60} mnt';
}
