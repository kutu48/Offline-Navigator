import 'package:offline_navigator/core/geo.dart';

/// Encoder matching decodePolyline6, only needed by tests.
String encodePolyline6(List<GeoPoint> points) {
  final out = StringBuffer();
  var lat = 0, lon = 0;
  void write(int delta) {
    var v = delta < 0 ? ~(delta << 1) : delta << 1;
    while (v >= 0x20) {
      out.writeCharCode((0x20 | (v & 0x1f)) + 63);
      v >>= 5;
    }
    out.writeCharCode(v + 63);
  }

  for (final p in points) {
    final a = (p.lat * 1e6).round(), o = (p.lon * 1e6).round();
    write(a - lat);
    write(o - lon);
    lat = a;
    lon = o;
  }
  return out.toString();
}
