import 'dart:convert';

import '../../../core/geo.dart';
import 'route_models.dart';

/// Motorcycle routing uses Valhalla's `motor_scooter` costing, which has no
/// access to motorways, so toll roads are never proposed.
const String costingName = 'motor_scooter';

Map<String, Object> costingOptions(RouteProfile profile, bool avoidSmallRoads) {
  final options = <String, Object>{'top_speed': 60, 'use_ferry': 0.3};
  switch (profile) {
    case RouteProfile.fastest:
      options['use_primary'] = 0.7;
    case RouteProfile.mainRoad:
      options['use_primary'] = 1.0;
      options['use_living_streets'] = 0.1;
      options['service_penalty'] = 60;
    case RouteProfile.easy:
      options['use_primary'] = 0.5;
      options['use_hills'] = 0.0;
      options['use_tracks'] = 0.0;
      options['maneuver_penalty'] = 30;
  }
  if (avoidSmallRoads) {
    options['use_living_streets'] = 0.0;
    options['use_tracks'] = 0.0;
    options['service_penalty'] = 120;
    options['service_factor'] = 2.0;
  }
  return options;
}

String buildRouteRequest({
  required GeoPoint origin,
  required GeoPoint destination,
  required RouteProfile profile,
  bool avoidSmallRoads = false,
  double? originHeading,
  int alternates = 2,
}) {
  return jsonEncode({
    'locations': [
      {
        'lat': origin.lat,
        'lon': origin.lon,
        if (originHeading != null) 'heading': originHeading.round() % 360,
        if (originHeading != null) 'heading_tolerance': 60,
      },
      {'lat': destination.lat, 'lon': destination.lon},
    ],
    'costing': costingName,
    'costing_options': {costingName: costingOptions(profile, avoidSmallRoads)},
    'alternates': alternates,
    'units': 'kilometers',
  });
}

/// Returns the main route followed by any alternates.
List<RoutePlan> parseRouteResponse(String body) {
  try {
    final json = jsonDecode(body) as Map<String, dynamic>;
    final alternates = (json['alternates'] as List?) ?? const [];
    return [
      _parseTrip(json['trip'] as Map<String, dynamic>),
      for (final a in alternates)
        _parseTrip((a as Map<String, dynamic>)['trip'] as Map<String, dynamic>),
    ];
  } on RoutingException {
    rethrow;
  } catch (e) {
    throw RoutingException('Jawaban mesin rute tidak terbaca ($e)');
  }
}

RoutePlan _parseTrip(Map<String, dynamic> trip) {
  final shape = <GeoPoint>[];
  final maneuvers = <Maneuver>[];
  for (final leg in (trip['legs'] as List).cast<Map<String, dynamic>>()) {
    final offset = shape.length;
    shape.addAll(decodePolyline6(leg['shape'] as String));
    for (final m in (leg['maneuvers'] as List).cast<Map<String, dynamic>>()) {
      maneuvers.add(Maneuver(
        type: m['type'] as int,
        beginShapeIndex: offset + (m['begin_shape_index'] as int),
        lengthM: (m['length'] as num).toDouble() * 1000,
        timeS: (m['time'] as num).toDouble(),
        streetNames: ((m['street_names'] as List?) ?? const []).cast<String>(),
        roundaboutExit: m['roundabout_exit_count'] as int?,
      ));
    }
  }
  if (shape.length < 2) throw const RoutingException('Rute kosong');
  final summary = trip['summary'] as Map<String, dynamic>;
  return RoutePlan(
    shape: shape,
    maneuvers: maneuvers,
    lengthM: (summary['length'] as num).toDouble() * 1000,
    timeS: (summary['time'] as num).toDouble(),
    hasToll: summary['has_toll'] == true,
  );
}

/// Turns an engine error such as `ValhallaError(code=171, ...)` into a message
/// for the rider.
String describeRoutingError(String? raw) {
  final code = RegExp(r'code=(\d+)').firstMatch(raw ?? '')?.group(1);
  return switch (code) {
    '170' || '171' =>
      'Tidak ada jalan di data offline dekat titik asal atau tujuan.',
    '442' => 'Tidak ditemukan jalur yang menghubungkan kedua titik.',
    '154' => 'Jarak rute melebihi batas mesin.',
    _ => 'Gagal menghitung rute: ${raw ?? 'kesalahan tidak dikenal'}',
  };
}
