import '../../../core/geo.dart';

/// Road preference. Small roads are penalised, never excluded, so that every
/// destination stays reachable.
enum RouteProfile {
  fastest('Tercepat'),
  mainRoad('Jalan utama'),
  easy('Berkendara santai');

  const RouteProfile(this.label);
  final String label;
}

class Maneuver {
  const Maneuver({
    required this.type,
    required this.beginShapeIndex,
    required this.lengthM,
    required this.timeS,
    this.streetNames = const [],
    this.roundaboutExit,
  });

  /// Valhalla maneuver type code.
  final int type;
  final int beginShapeIndex;
  final double lengthM;
  final double timeS;
  final List<String> streetNames;
  final int? roundaboutExit;
}

class RoutePlan {
  const RoutePlan({
    required this.shape,
    required this.maneuvers,
    required this.lengthM,
    required this.timeS,
    this.hasToll = false,
  });

  final List<GeoPoint> shape;
  final List<Maneuver> maneuvers;
  final double lengthM;
  final double timeS;
  final bool hasToll;
}

class RoutingException implements Exception {
  const RoutingException(this.message);
  final String message;
  @override
  String toString() => message;
}
