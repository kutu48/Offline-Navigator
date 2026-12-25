import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:offline_navigator/core/geo.dart';
import 'package:offline_navigator/features/downloads/domain/region.dart';
import 'package:offline_navigator/features/routing/data/routing_engine.dart';
import 'package:offline_navigator/features/routing/domain/route_models.dart';
import 'package:offline_navigator/features/routing/domain/valhalla_codec.dart';

import 'support.dart';

const _a = GeoPoint(-6.10, 106.10);
const _b = GeoPoint(-6.10, 106.11);

InstalledRegion _region(String id, List<num> bounds) => InstalledRegion(
    RegionManifest(
        regionId: id,
        name: id,
        bounds: GeoBounds.fromList(bounds),
        version: '1',
        sizeBytes: 0,
        files: const {}),
    '/x/$id');

void main() {
  test('polyline6 round trip', () {
    final back = decodePolyline6(encodePolyline6([_a, _b]));
    expect(back.length, 2);
    expect(back.last.lat, closeTo(_b.lat, 1e-6));
    expect(back.last.lon, closeTo(_b.lon, 1e-6));
    expect(() => decodePolyline6('_'), throwsFormatException);
  });

  test('request uses motor_scooter and penalises small roads', () {
    final r = jsonDecode(buildRouteRequest(
        origin: _a,
        destination: _b,
        profile: RouteProfile.fastest,
        avoidSmallRoads: true,
        originHeading: 361)) as Map;
    expect(r['costing'], 'motor_scooter');
    final o = (r['costing_options'] as Map)['motor_scooter'] as Map;
    expect(o['service_penalty'], greaterThan(0));
    expect((r['locations'] as List).first['heading'], 1);
  });

  test('parses main route and alternates', () {
    final trip = {
      'legs': [
        {
          'shape': encodePolyline6([_a, _b]),
          'maneuvers': [
            {'type': 1, 'begin_shape_index': 0, 'length': 1.1, 'time': 100},
            {'type': 4, 'begin_shape_index': 1, 'length': 0, 'time': 0},
          ],
        }
      ],
      'summary': {'length': 1.1, 'time': 100, 'has_toll': false},
    };
    final routes = parseRouteResponse(jsonEncode({
      'trip': trip,
      'alternates': [
        {'trip': trip}
      ],
    }));
    expect(routes.length, 2);
    expect(routes.first.lengthM, closeTo(1100, 0.1));
    expect(routes.first.maneuvers.length, 2);
    expect(() => parseRouteResponse('nope'), throwsA(isA<RoutingException>()));
  });

  test('missing coverage is reported clearly', () {
    final regions = [_region('banten', [105.0, -7.1, 106.8, -5.8])];
    expect(regionFor(regions, _a, _b).manifest.regionId, 'banten');
    expect(() => regionFor(const [], _a, _b),
        throwsA(isA<RoutingException>()));
    expect(
        () => regionFor(regions, _a, const GeoPoint(-7.8, 110.4)),
        throwsA(isA<RoutingException>()
            .having((e) => e.message, 'message', contains('Tujuan'))));
    expect(describeRoutingError('ValhallaError(code=171, No suitable edges)'),
        contains('data offline'));
  });
}
