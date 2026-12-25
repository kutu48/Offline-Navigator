import '../../../core/geo.dart';

class GpsFix {
  const GpsFix({
    required this.point,
    required this.time,
    required this.accuracyM,
    this.speedMps = 0,
    this.headingDeg,
  });

  final GeoPoint point;
  final DateTime time;
  final double accuracyM;
  final double speedMps;
  final double? headingDeg;
}

/// Drops inaccurate fixes and impossible jumps, and steadies speed and heading.
class GpsFilter {
  static const double maxAccuracyM = 50;
  static const double maxSpeedMps = 70; // 252 km/h
  static const int _jumpsBeforeAccepting = 3;

  GpsFix? _last;
  int _jumps = 0;

  /// Returns the cleaned fix, or null when [raw] should be ignored.
  GpsFix? add(GpsFix raw) {
    if (raw.accuracyM > maxAccuracyM) return null;
    final last = _last;
    if (last != null) {
      final dt = raw.time.difference(last.time).inMilliseconds / 1000;
      if (dt <= 0) return null;
      final slack = raw.accuracyM + last.accuracyM;
      if (distanceM(last.point, raw.point) - slack > maxSpeedMps * dt) {
        // Several "jumps" in a row mean the old position was the wrong one.
        if (++_jumps < _jumpsBeforeAccepting) return null;
      }
    }
    _jumps = 0;
    var speed = raw.speedMps.isFinite && raw.speedMps > 0 ? raw.speedMps : 0.0;
    if (speed < 0.8) speed = 0; // standing still jitter
    // Heading from GNSS is noise when not moving, so keep the last good one.
    final heading = speed > 1.5 ? raw.headingDeg : last?.headingDeg;
    return _last = GpsFix(
      point: raw.point,
      time: raw.time,
      accuracyM: raw.accuracyM,
      speedMps: speed,
      headingDeg: heading,
    );
  }

  void reset() {
    _last = null;
    _jumps = 0;
  }
}
