import 'package:flutter_test/flutter_test.dart';
import 'package:offline_navigator/core/geo.dart';
import 'package:offline_navigator/features/guidance/domain/instructions.dart';
import 'package:offline_navigator/features/guidance/domain/route_tracker.dart';
import 'package:offline_navigator/features/location/domain/gps_filter.dart';
import 'package:offline_navigator/features/routing/domain/route_models.dart';

// East along a parallel for ~1.1 km, then north for ~1.1 km.
const _shape = [
  GeoPoint(-6.100, 106.100),
  GeoPoint(-6.100, 106.110),
  GeoPoint(-6.090, 106.110),
];

const _route = RoutePlan(
  shape: _shape,
  maneuvers: [
    Maneuver(type: 1, beginShapeIndex: 0, lengthM: 1105, timeS: 100),
    Maneuver(
        type: 15,
        beginShapeIndex: 1,
        lengthM: 1112,
        timeS: 100,
        streetNames: ['Jalan Melati']),
    Maneuver(type: 4, beginShapeIndex: 2, lengthM: 0, timeS: 0),
  ],
  lengthM: 2217,
  timeS: 200,
);

var _clock = DateTime(2026, 1, 1);

GpsFix _fix(double lat, double lon,
    {double speed = 8, double? heading, double accuracy = 8}) {
  _clock = _clock.add(const Duration(seconds: 1));
  return GpsFix(
      point: GeoPoint(lat, lon),
      time: _clock,
      accuracyM: accuracy,
      speedMps: speed,
      headingDeg: heading);
}

void main() {
  test('announces the turn once from far and once when near', () {
    final t = RouteTracker(_route);
    expect(t.update(_fix(-6.1, 106.101)).announcement, isNull);
    final far = t.update(_fix(-6.1, 106.1083)); // ~190 m before the turn
    expect(far.announcement, startsWith('Dalam '));
    expect(far.announcement, contains('belok kiri ke Jalan Melati'));
    expect(t.update(_fix(-6.1, 106.1084)).announcement, isNull);
    final near = t.update(_fix(-6.1, 106.1097));
    expect(near.announcement, 'Belok kiri ke Jalan Melati');
    expect(t.update(_fix(-6.1, 106.1098)).announcement, isNull);
  });

  test('flags off route only after several fixes, and recovers', () {
    final t = RouteTracker(_route);
    expect(t.update(_fix(-6.102, 106.103)).offRoute, isFalse);
    expect(t.update(_fix(-6.102, 106.104)).offRoute, isFalse);
    expect(t.update(_fix(-6.102, 106.105)).offRoute, isTrue);
    expect(t.update(_fix(-6.1, 106.106)).offRoute, isFalse);
  });

  test('driving the wrong way counts as off route', () {
    final t = RouteTracker(_route);
    late GuidanceState g;
    for (final lon in [106.105, 106.104, 106.103]) {
      g = t.update(_fix(-6.1, lon, heading: 270));
    }
    expect(g.offRoute, isTrue);
  });

  test('arrives at the end', () {
    final t = RouteTracker(_route);
    final g = t.update(_fix(-6.0901, 106.110));
    expect(g.arrived, isTrue);
    expect(g.announcement, 'Anda telah sampai di tujuan');
    expect(g.remainingM, lessThan(30));
  });

  test('gps filter drops poor fixes and jumps', () {
    final f = GpsFilter();
    expect(f.add(_fix(-6.1, 106.1, accuracy: 200)), isNull);
    expect(f.add(_fix(-6.1, 106.1)), isNotNull);
    expect(f.add(_fix(-6.2, 106.1)), isNull); // 11 km in one second
    expect(f.add(_fix(-6.1, 106.1001, speed: 0.3))!.speedMps, 0);
  });

  test('spoken distances', () {
    expect(spokenDistance(187), '200 meter');
    expect(spokenDistance(1540), '1,5 kilometer');
    expect(spokenDistance(2000), '2 kilometer');
  });
}
