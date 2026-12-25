import 'dart:math' as math;

import '../../../core/geo.dart';
import '../../location/domain/gps_filter.dart';
import '../../routing/domain/route_models.dart';
import 'instructions.dart';

class GuidanceState {
  const GuidanceState({
    required this.snapped,
    required this.next,
    required this.distanceToNextM,
    required this.remainingM,
    required this.remainingS,
    required this.offRoute,
    required this.arrived,
    this.announcement,
  });

  final GeoPoint snapped;
  final Maneuver? next;
  final double distanceToNextM;
  final double remainingM;
  final double remainingS;
  final bool offRoute;
  final bool arrived;

  /// Sentence to speak now, if any.
  final String? announcement;
}

/// Follows one route: snaps fixes to it, reports the next turn, decides when to
/// speak and when the rider has left it.
class RouteTracker {
  RouteTracker(this.route) {
    _cumulative = List<double>.filled(route.shape.length, 0);
    for (var i = 1; i < route.shape.length; i++) {
      _cumulative[i] =
          _cumulative[i - 1] + distanceM(route.shape[i - 1], route.shape[i]);
    }
  }

  static const double offRouteBaseM = 40;
  static const int offRouteFixes = 3;
  static const double arrivalM = 30;
  static const int _window = 60;

  final RoutePlan route;
  late final List<double> _cumulative;
  int _segment = 0;
  int _offCount = 0;
  final Set<String> _spoken = {};

  GuidanceState update(GpsFix fix) {
    var best = _search(fix, math.max(0, _segment - 3),
        math.min(route.shape.length - 1, _segment + _window));
    final limit = math.max(offRouteBaseM, fix.accuracyM * 1.5);
    // Lost the local window (tunnel, long gap): look at the whole route.
    if (best.$2.distance > limit) {
      best = _search(fix, 0, route.shape.length - 1);
    }
    final (segment, projection) = best;

    final heading = fix.headingDeg;
    final wrongWay = heading != null &&
        fix.speedMps > 5 &&
        angleDiffDeg(heading,
                bearingDeg(route.shape[segment], route.shape[segment + 1])) >
            135;
    if (projection.distance > limit || wrongWay) {
      _offCount++;
    } else {
      _offCount = 0;
      _segment = segment;
    }

    final done = _cumulative[_segment] +
        (_offCount == 0
            ? projection.t *
                (_cumulative[_segment + 1] - _cumulative[_segment])
            : 0);
    final total = _cumulative.last;
    final remaining = math.max(0.0, total - done);

    Maneuver? next;
    var toNext = remaining;
    var nextIndex = -1;
    for (var i = 0; i < route.maneuvers.length; i++) {
      final at = _cumulative[math.min(
          route.maneuvers[i].beginShapeIndex, _cumulative.length - 1)];
      if (at > done + 5) {
        next = route.maneuvers[i];
        nextIndex = i;
        toNext = at - done;
        break;
      }
    }

    final arrived = remaining <= arrivalM && _offCount == 0;
    final offRoute = _offCount >= offRouteFixes;

    String? say;
    if (arrived) {
      if (_spoken.add('arrived')) say = 'Anda telah sampai di tujuan';
    } else if (next != null && _offCount == 0) {
      final near = math.max(40.0, fix.speedMps * 6);
      final far = math.max(250.0, fix.speedMps * 20);
      if (toNext <= near) {
        if (_spoken.add('near$nextIndex')) say = instructionText(next);
        _spoken.add('far$nextIndex');
      } else if (toNext <= far) {
        if (_spoken.add('far$nextIndex')) {
          final text = instructionText(next);
          say = 'Dalam ${spokenDistance(toNext)}, '
              '${text[0].toLowerCase()}${text.substring(1)}';
        }
      }
    }

    return GuidanceState(
      snapped: offRoute ? fix.point : projection.point,
      next: next,
      distanceToNextM: toNext,
      remainingM: remaining,
      remainingS: total == 0 ? 0 : route.timeS * remaining / total,
      offRoute: offRoute,
      arrived: arrived,
      announcement: say,
    );
  }

  (int, SegmentProjection) _search(GpsFix fix, int from, int to) {
    var bestIndex = from;
    SegmentProjection? best;
    for (var i = from; i < to; i++) {
      final p =
          projectOnSegment(fix.point, route.shape[i], route.shape[i + 1]);
      if (best == null || p.distance < best.distance) {
        best = p;
        bestIndex = i;
      }
    }
    // from == to only at the very end of the route.
    if (best == null) {
      bestIndex = route.shape.length - 2;
      best = projectOnSegment(
          fix.point, route.shape[bestIndex], route.shape[bestIndex + 1]);
    }
    return (bestIndex, best);
  }
}
