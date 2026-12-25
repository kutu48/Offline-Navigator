import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../core/geo.dart';
import '../features/downloads/data/region_store.dart';
import '../features/guidance/domain/route_tracker.dart';
import '../features/location/data/location_service.dart';
import '../features/location/domain/gps_filter.dart';
import '../features/routing/data/routing_engine.dart';
import '../features/routing/domain/route_models.dart';
import '../features/user_data/data/user_database.dart';
import '../features/voice/data/voice_service.dart';

class AppEnv {
  const AppEnv(this.db, this.store, this.downloadsDir);
  final UserDatabase db;
  final RegionStore store;
  final String downloadsDir;
}

final appEnvProvider = Provider<AppEnv>((ref) => throw UnimplementedError());

// ---- settings ----

enum MapAppearance { system, day, night }

class Settings {
  const Settings({
    this.profile = RouteProfile.fastest,
    this.avoidSmallRoads = false,
    this.voiceEnabled = true,
    this.voiceVolume = 1.0,
    this.useMph = false,
    this.appearance = MapAppearance.system,
    this.catalogUrl = '',
  });

  final RouteProfile profile;
  final bool avoidSmallRoads;
  final bool voiceEnabled;
  final double voiceVolume;
  final bool useMph;
  final MapAppearance appearance;
  final String catalogUrl;

  Settings copyWith({
    RouteProfile? profile,
    bool? avoidSmallRoads,
    bool? voiceEnabled,
    double? voiceVolume,
    bool? useMph,
    MapAppearance? appearance,
    String? catalogUrl,
  }) =>
      Settings(
        profile: profile ?? this.profile,
        avoidSmallRoads: avoidSmallRoads ?? this.avoidSmallRoads,
        voiceEnabled: voiceEnabled ?? this.voiceEnabled,
        voiceVolume: voiceVolume ?? this.voiceVolume,
        useMph: useMph ?? this.useMph,
        appearance: appearance ?? this.appearance,
        catalogUrl: catalogUrl ?? this.catalogUrl,
      );

  static Settings load(UserDatabase db) => Settings(
        profile: RouteProfile.values.asNameMap()[db.setting('profile')] ??
            RouteProfile.fastest,
        avoidSmallRoads: db.setting('avoidSmallRoads') == 'true',
        voiceEnabled: db.setting('voiceEnabled') != 'false',
        voiceVolume: double.tryParse(db.setting('voiceVolume') ?? '') ?? 1.0,
        useMph: db.setting('useMph') == 'true',
        appearance:
            MapAppearance.values.asNameMap()[db.setting('appearance')] ??
                MapAppearance.system,
        catalogUrl: db.setting('catalogUrl') ?? '',
      );

  void save(UserDatabase db) {
    db
      ..setSetting('profile', profile.name)
      ..setSetting('avoidSmallRoads', '$avoidSmallRoads')
      ..setSetting('voiceEnabled', '$voiceEnabled')
      ..setSetting('voiceVolume', '$voiceVolume')
      ..setSetting('useMph', '$useMph')
      ..setSetting('appearance', appearance.name)
      ..setSetting('catalogUrl', catalogUrl);
  }
}

class SettingsNotifier extends Notifier<Settings> {
  @override
  Settings build() => Settings.load(ref.watch(appEnvProvider).db);

  void set(Settings value) {
    value.save(ref.read(appEnvProvider).db);
    state = value;
  }
}

final settingsProvider =
    NotifierProvider<SettingsNotifier, Settings>(SettingsNotifier.new);

// ---- regions ----

class RegionsNotifier extends Notifier<ScanResult> {
  @override
  ScanResult build() => ref.watch(appEnvProvider).store.scan();

  void refresh() => state = ref.read(appEnvProvider).store.scan();
}

final regionsProvider =
    NotifierProvider<RegionsNotifier, ScanResult>(RegionsNotifier.new);

// ---- services ----

final locationServiceProvider =
    Provider<LocationService>((ref) => GeolocatorLocationService());

final voiceServiceProvider =
    Provider<VoiceService>((ref) => TtsVoiceService());

final routingEngineProvider = Provider<RoutingEngine>(
    (ref) => ValhallaRoutingEngine(() => ref.read(regionsProvider).installed));

// ---- location ----

class LocationState {
  const LocationState({this.fix, this.error, this.signalLost = false});
  final GpsFix? fix;
  final String? error;
  final bool signalLost;
}

class LocationController extends Notifier<LocationState> {
  static const Duration _lostAfter = Duration(seconds: 8);

  final GpsFilter _filter = GpsFilter();
  StreamSubscription<GpsFix>? _sub;
  Timer? _watchdog;
  Future<void> _pending = Future.value();

  @override
  LocationState build() {
    ref.onDispose(() {
      _watchdog?.cancel();
      _sub?.cancel();
    });
    return const LocationState();
  }

  /// (Re)starts positioning. Calls are serialised: the previous stream has to
  /// be fully cancelled before new settings take effect.
  Future<void> start({bool background = false}) =>
      _pending = _pending.then((_) async {
        await _sub?.cancel();
        _watchdog?.cancel();
        state = LocationState(fix: state.fix);
        _sub = ref
            .read(locationServiceProvider)
            .fixes(background: background)
            .listen(_onFix, onError: (Object e) {
          state = LocationState(fix: state.fix, error: '$e');
        });
      });

  void _onFix(GpsFix raw) {
    final fix = _filter.add(raw);
    if (fix == null) return;
    _watchdog?.cancel();
    _watchdog = Timer(_lostAfter, () {
      state = LocationState(fix: state.fix, signalLost: true);
    });
    state = LocationState(fix: fix);
  }
}

final locationProvider = NotifierProvider<LocationController, LocationState>(
    LocationController.new);

// ---- navigation ----

class NavState {
  const NavState({
    this.origin,
    this.destination,
    this.destinationName = '',
    this.routes = const [],
    this.selected = 0,
    this.guiding = false,
    this.guidance,
    this.busy = false,
    this.message,
  });

  /// Null means "start from the current position".
  final GeoPoint? origin;
  final GeoPoint? destination;
  final String destinationName;
  final List<RoutePlan> routes;
  final int selected;
  final bool guiding;
  final GuidanceState? guidance;
  final bool busy;
  final String? message;

  RoutePlan? get route => routes.isEmpty ? null : routes[selected];

  NavState copyWith({
    List<RoutePlan>? routes,
    int? selected,
    bool? guiding,
    GuidanceState? guidance,
    bool? busy,
    String? message,
  }) =>
      NavState(
        origin: origin,
        destination: destination,
        destinationName: destinationName,
        routes: routes ?? this.routes,
        selected: selected ?? this.selected,
        guiding: guiding ?? this.guiding,
        guidance: guidance ?? this.guidance,
        busy: busy ?? this.busy,
        message: message,
      );
}

class NavigationController extends Notifier<NavState> {
  static const Duration _rerouteCooldown = Duration(seconds: 10);

  RouteTracker? _tracker;
  DateTime? _lastReroute;
  DateTime? _tripStart;
  GpsFix? _lastTripFix;
  double _travelledM = 0;
  int _request = 0; // drops results of superseded route calculations

  @override
  NavState build() {
    ref.listen(locationProvider, (_, next) {
      final fix = next.fix;
      if (fix != null && !next.signalLost) _onFix(fix);
    });
    return const NavState();
  }

  Future<void> setDestination(GeoPoint point, String name) {
    state = NavState(
        origin: state.origin, destination: point, destinationName: name);
    return calculate();
  }

  Future<void> setOrigin(GeoPoint? point) {
    state = NavState(
        origin: point,
        destination: state.destination,
        destinationName: state.destinationName);
    return state.destination == null ? Future.value() : calculate();
  }

  Future<void> calculate() async {
    final destination = state.destination;
    if (destination == null) return;
    final fix = ref.read(locationProvider).fix;
    final origin = state.origin ?? fix?.point;
    if (origin == null) {
      state = state.copyWith(message: 'Menunggu sinyal GPS...');
      return;
    }
    final id = ++_request;
    state = state.copyWith(busy: true, routes: const [], selected: 0);
    try {
      final routes = await _route(origin, destination,
          state.origin == null ? fix?.headingDeg : null, 2);
      if (id != _request) return;
      state = state.copyWith(busy: false, routes: routes);
    } on RoutingException catch (e) {
      if (id != _request) return;
      state = state.copyWith(busy: false, message: e.message);
    }
  }

  Future<List<RoutePlan>> _route(GeoPoint origin, GeoPoint destination,
      double? heading, int alternates) {
    final s = ref.read(settingsProvider);
    return ref.read(routingEngineProvider).route(
          origin: origin,
          destination: destination,
          profile: s.profile,
          avoidSmallRoads: s.avoidSmallRoads,
          originHeading: heading,
        );
  }

  void select(int index) => state = state.copyWith(selected: index);

  Future<void> startGuidance() async {
    final route = state.route;
    if (route == null) return;
    _tracker = RouteTracker(route);
    _tripStart = DateTime.now();
    _lastTripFix = null;
    _travelledM = 0;
    _lastReroute = null;
    state = state.copyWith(guiding: true);
    final settings = ref.read(settingsProvider);
    if (settings.voiceEnabled) {
      final warning = await ref
          .read(voiceServiceProvider)
          .prepare(settings.voiceVolume);
      if (warning != null && state.guiding) {
        state = state.copyWith(message: warning);
      }
    }
    await WakelockPlus.enable().catchError((_) {});
    await ref.read(locationProvider.notifier).start(background: true);
    final fix = ref.read(locationProvider).fix;
    if (fix != null && state.guiding) _onFix(fix);
  }

  /// Ends guidance and/or discards the planned route.
  Future<void> stop({bool arrived = false}) async {
    final wasGuiding = state.guiding;
    final start = _tripStart;
    _request++;
    if (wasGuiding && start != null) {
      ref.read(appEnvProvider).db.addTrip(start, DateTime.now(),
          state.destinationName, _travelledM, arrived);
    }
    _tracker = null;
    _tripStart = null;
    state = const NavState();
    if (!wasGuiding) return;
    await ref.read(voiceServiceProvider).stop();
    await WakelockPlus.disable().catchError((_) {});
    await ref.read(locationProvider.notifier).start();
  }

  void _onFix(GpsFix fix) {
    final tracker = _tracker;
    if (!state.guiding || tracker == null) {
      // A destination picked before the first GPS fix.
      if (state.destination != null &&
          state.routes.isEmpty &&
          !state.busy &&
          state.message == 'Menunggu sinyal GPS...') {
        calculate();
      }
      return;
    }
    final last = _lastTripFix;
    if (last != null && fix.speedMps > 0) {
      _travelledM += distanceM(last.point, fix.point);
    }
    _lastTripFix = fix;

    final g = tracker.update(fix);
    state = state.copyWith(guidance: g, message: state.message);
    final say = g.announcement;
    if (say != null) _speak(say);
    if (g.offRoute) _reroute(fix);
  }

  void _speak(String text) {
    if (ref.read(settingsProvider).voiceEnabled) {
      ref.read(voiceServiceProvider).speak(text);
    }
  }

  Future<void> _reroute(GpsFix fix) async {
    final now = DateTime.now();
    final destination = state.destination;
    if (destination == null || state.busy) return;
    if (_lastReroute != null &&
        now.difference(_lastReroute!) < _rerouteCooldown) {
      return;
    }
    _lastReroute = now;
    final id = ++_request;
    state = state.copyWith(busy: true);
    _speak('Menghitung ulang rute');
    try {
      final routes = await _route(fix.point, destination, fix.headingDeg, 0);
      if (id != _request) return;
      _tracker = RouteTracker(routes.first);
      state = state.copyWith(busy: false, routes: routes, selected: 0);
    } on RoutingException catch (e) {
      if (id != _request) return;
      state = state.copyWith(busy: false, message: e.message);
    }
  }
}

final navigationProvider =
    NotifierProvider<NavigationController, NavState>(NavigationController.new);
