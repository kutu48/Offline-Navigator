import 'package:flutter/services.dart';

import '../../../core/geo.dart';
import '../../downloads/domain/region.dart';
import '../domain/route_models.dart';
import '../domain/valhalla_codec.dart';

abstract interface class RoutingEngine {
  Future<List<RoutePlan>> route({
    required GeoPoint origin,
    required GeoPoint destination,
    required RouteProfile profile,
    bool avoidSmallRoads,
    double? originHeading,
  });
}

/// The region whose routing graph covers both points. Graphs of separate
/// packages are not joined, so a trip cannot cross packages.
InstalledRegion regionFor(
    List<InstalledRegion> regions, GeoPoint origin, GeoPoint destination) {
  if (regions.isEmpty) {
    throw const RoutingException('Belum ada wilayah offline terpasang.');
  }
  for (final r in regions) {
    if (r.bounds.contains(origin) && r.bounds.contains(destination)) return r;
  }
  if (!regions.any((r) => r.bounds.contains(origin))) {
    throw const RoutingException('Posisi asal di luar wilayah yang diunduh.');
  }
  throw const RoutingException(
      'Tujuan di luar wilayah yang diunduh untuk posisi asal ini.');
}

class ValhallaRoutingEngine implements RoutingEngine {
  ValhallaRoutingEngine(this.regions,
      {this.channel = const MethodChannel('offline_navigator/routing')});

  final List<InstalledRegion> Function() regions;
  final MethodChannel channel;

  @override
  Future<List<RoutePlan>> route({
    required GeoPoint origin,
    required GeoPoint destination,
    required RouteProfile profile,
    bool avoidSmallRoads = false,
    double? originHeading,
  }) async {
    final region = regionFor(regions(), origin, destination);
    try {
      final body = await channel.invokeMethod<String>('route', {
        'tileExtract': region.routingTarPath,
        'request': buildRouteRequest(
          origin: origin,
          destination: destination,
          profile: profile,
          avoidSmallRoads: avoidSmallRoads,
          originHeading: originHeading,
        ),
      });
      return parseRouteResponse(body!);
    } on MissingPluginException {
      throw const RoutingException(
          'Mesin rute belum tersedia di platform ini.');
    } on PlatformException catch (e) {
      throw RoutingException(describeRoutingError(e.message));
    }
  }
}
