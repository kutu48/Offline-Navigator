import 'dart:io';
import 'dart:math' show Point;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../../../app/providers.dart';
import '../../../core/geo.dart';
import '../../downloads/domain/region.dart';
import '../../downloads/presentation/regions_screen.dart';
import '../../guidance/presentation/navigation_panels.dart';
import '../../search/presentation/search_screen.dart';
import '../../settings/presentation/settings_screen.dart';
import '../../user_data/presentation/places_screen.dart';
import '../data/map_style.dart';

LatLng _latLng(GeoPoint p) => LatLng(p.lat, p.lon);

class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> {
  MapLibreMapController? _map;
  bool _styleReady = false;
  MyLocationTrackingMode _tracking = MyLocationTrackingMode.tracking;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
        (_) => ref.read(locationProvider.notifier).start());
  }

  /// The region under the rider, else the first installed one.
  InstalledRegion? _visibleRegion(GeoPoint? at) {
    final installed = ref.watch(regionsProvider).installed;
    if (installed.isEmpty) return null;
    return installed.firstWhere(
        (r) => at != null && r.bounds.contains(at),
        orElse: () => installed.first);
  }

  Future<void> _onStyleLoaded() async {
    final map = _map;
    if (map == null) return;
    const empty = {'type': 'FeatureCollection', 'features': <Object>[]};
    await map.addGeoJsonSource('alternates', empty);
    await map.addGeoJsonSource('route', empty);
    await map.addGeoJsonSource('pins', empty);
    await map.addLineLayer(
        'alternates',
        'alternates-line',
        const LineLayerProperties(
            lineColor: '#78909c', lineWidth: 5, lineCap: 'round'));
    await map.addLineLayer(
        'route',
        'route-line',
        const LineLayerProperties(
            lineColor: '#1565c0', lineWidth: 7, lineCap: 'round'));
    await map.addCircleLayer(
        'pins',
        'pins-circle',
        const CircleLayerProperties(
            circleColor: '#c62828',
            circleRadius: 8,
            circleStrokeColor: '#ffffff',
            circleStrokeWidth: 2));
    _styleReady = true;
    await _drawRoute(ref.read(navigationProvider));
  }

  Map<String, Object> _lines(Iterable<List<GeoPoint>> lines) => {
        'type': 'FeatureCollection',
        'features': [
          for (final line in lines)
            {
              'type': 'Feature',
              'properties': <String, Object>{},
              'geometry': {
                'type': 'LineString',
                'coordinates': [
                  for (final p in line) [p.lon, p.lat],
                ],
              },
            },
        ],
      };

  Future<void> _drawRoute(NavState nav) async {
    final map = _map;
    if (map == null || !_styleReady) return;
    await map.setGeoJsonSource(
        'alternates',
        _lines([
          if (!nav.guiding)
            for (var i = 0; i < nav.routes.length; i++)
              if (i != nav.selected) nav.routes[i].shape,
        ]));
    await map.setGeoJsonSource(
        'route', _lines([if (nav.route != null) nav.route!.shape]));
    await map.setGeoJsonSource('pins', {
      'type': 'FeatureCollection',
      'features': [
        for (final p in [nav.origin, nav.destination])
          if (p != null)
            {
              'type': 'Feature',
              'properties': <String, Object>{},
              'geometry': {
                'type': 'Point',
                'coordinates': [p.lon, p.lat],
              },
            },
      ],
    });
  }

  void _follow(MyLocationTrackingMode mode) {
    setState(() => _tracking = mode);
    _map?.updateMyLocationTrackingMode(mode);
  }

  void _openPointMenu(GeoPoint point) {
    if (ref.read(navigationProvider).guiding) return;
    final name = '${point.lat.toStringAsFixed(5)}, '
        '${point.lon.toStringAsFixed(5)}';
    showModalBottomSheet<void>(
      context: context,
      builder: (sheet) {
        Widget item(IconData icon, String label, VoidCallback run) => ListTile(
              leading: Icon(icon),
              title: Text(label),
              onTap: () {
                Navigator.pop(sheet);
                run();
              },
            );
        final nav = ref.read(navigationProvider.notifier);
        return SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(title: Text(name)),
            item(Icons.flag, 'Jadikan tujuan',
                () => nav.setDestination(point, name)),
            item(Icons.trip_origin, 'Jadikan titik asal',
                () => nav.setOrigin(point)),
            item(Icons.my_location, 'Asal dari posisi saya',
                () => nav.setOrigin(null)),
            item(Icons.star, 'Simpan ke favorit',
                () => ref.read(appEnvProvider).db.addFavorite(name, point)),
          ]),
        );
      },
    );
  }

  void _push(Widget screen) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final location = ref.watch(locationProvider);
    final nav = ref.watch(navigationProvider);
    final settings = ref.watch(settingsProvider);
    ref.listen(navigationProvider, (before, next) {
      _drawRoute(next);
      if (before?.guiding != next.guiding) {
        _follow(next.guiding
            ? MyLocationTrackingMode.trackingGps
            : MyLocationTrackingMode.tracking);
      }
    });

    final fix = location.fix;
    final region = _visibleRegion(fix?.point);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final style = buildMapStyle(
      mbtilesPath: region?.mbtilesPath,
      glyphsDir: region != null && Directory(region.glyphsPath).existsSync()
          ? region.glyphsPath
          : null,
      dark: dark,
    );
    final speed = (fix?.speedMps ?? 0) * (settings.useMph ? 2.23694 : 3.6);

    return Scaffold(
      body: Stack(children: [
        MapLibreMap(
          // A new style rebuilds the map; layers are re-added on load.
          key: ValueKey(style),
          styleString: style,
          initialCameraPosition: CameraPosition(
            target: _latLng(fix?.point ??
                region?.bounds.center ??
                const GeoPoint(-6.12, 106.15)),
            zoom: 13,
          ),
          onMapCreated: (c) {
            _map = c;
            _styleReady = false;
          },
          onStyleLoadedCallback: _onStyleLoaded,
          onMapLongClick: (_, at) =>
              _openPointMenu(GeoPoint(at.latitude, at.longitude)),
          myLocationEnabled: fix != null,
          myLocationTrackingMode:
              fix == null ? MyLocationTrackingMode.none : _tracking,
          myLocationRenderMode: fix == null
              ? MyLocationRenderMode.normal
              : MyLocationRenderMode.compass,
          onCameraTrackingDismissed: () =>
              setState(() => _tracking = MyLocationTrackingMode.none),
          compassEnabled: true,
          compassViewMargins: const Point(12, 180),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (nav.guiding)
                  const GuidanceBanner()
                else
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.search),
                      title: const Text('Cari tujuan'),
                      onTap: () => _push(const SearchScreen()),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(
                          tooltip: 'Favorit dan riwayat',
                          icon: const Icon(Icons.star_outline),
                          onPressed: () => _push(const PlacesScreen()),
                        ),
                        IconButton(
                          tooltip: 'Pengaturan',
                          icon: const Icon(Icons.settings_outlined),
                          onPressed: () => _push(const SettingsScreen()),
                        ),
                      ]),
                    ),
                  ),
                if (location.error != null)
                  _Notice(location.error!,
                      onTap: () =>
                          ref.read(locationProvider.notifier).start()),
                if (location.signalLost) const _Notice('Sinyal GPS hilang'),
                if (region == null)
                  _Notice('Belum ada peta offline. Ketuk untuk mengunduh.',
                      onTap: () => _push(const RegionsScreen())),
                const Spacer(),
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(children: [
                        Text('${speed.round()}',
                            style: Theme.of(context).textTheme.headlineMedium),
                        Text(settings.useMph ? 'mph' : 'km/jam'),
                      ]),
                    ),
                  ),
                  const Spacer(),
                  Column(children: [
                    _MapButton(Icons.add, 'Perbesar',
                        () => _map?.animateCamera(CameraUpdate.zoomIn())),
                    _MapButton(Icons.remove, 'Perkecil',
                        () => _map?.animateCamera(CameraUpdate.zoomOut())),
                    _MapButton(
                      _tracking == MyLocationTrackingMode.trackingCompass
                          ? Icons.explore
                          : Icons.my_location,
                      'Ikuti posisi / arah HP',
                      () => _follow(
                          _tracking == MyLocationTrackingMode.tracking
                              ? MyLocationTrackingMode.trackingCompass
                              : MyLocationTrackingMode.tracking),
                    ),
                    _MapButton(Icons.download, 'Peta offline',
                        () => _push(const RegionsScreen())),
                  ]),
                ]),
                if (fix != null)
                  Text(
                    '${fix.point.lat.toStringAsFixed(5)}, '
                    '${fix.point.lon.toStringAsFixed(5)}  '
                    '±${fix.accuracyM.round()} m',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                Text('© OpenStreetMap contributors © OpenMapTiles',
                    style: Theme.of(context).textTheme.labelSmall),
                const RoutePanel(),
              ],
            ),
          ),
        ),
      ]),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice(this.text, {this.onTap});
  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Card(
        color: Theme.of(context).colorScheme.errorContainer,
        child: ListTile(dense: true, title: Text(text), onTap: onTap),
      );
}

class _MapButton extends StatelessWidget {
  const _MapButton(this.icon, this.tooltip, this.onPressed);
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: IconButton.filledTonal(
            tooltip: tooltip, icon: Icon(icon), onPressed: onPressed),
      );
}
