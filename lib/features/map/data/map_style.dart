import 'dart:convert';

/// Original minimal style for OpenMapTiles-schema vector tiles, built entirely
/// from local files. Without [glyphsDir] the map has no text labels.
String buildMapStyle({String? mbtilesPath, String? glyphsDir, bool dark = false}) {
  final bg = dark ? '#1b1f24' : '#f2efe9';
  final water = dark ? '#10304a' : '#a9d3df';
  final green = dark ? '#1f2d22' : '#d5e8c8';
  final casing = dark ? '#000000' : '#b9b0a2';
  final minor = dark ? '#454b54' : '#ffffff';
  final major = dark ? '#6b6f45' : '#ffe08a';
  final motorway = dark ? '#7a4b3a' : '#f4a582';
  final text = dark ? '#e6e6e6' : '#333333';

  Map<String, Object> fill(String id, String layer, String color) => {
        'id': id, 'type': 'fill', 'source': 'region', 'source-layer': layer,
        'paint': {'fill-color': color},
      };
  Map<String, Object> road(String id, List<String> classes, String color,
          num width) =>
      {
        'id': id, 'type': 'line', 'source': 'region',
        'source-layer': 'transportation',
        'filter': ['match', ['get', 'class'], classes, true, false],
        'layout': {'line-cap': 'round', 'line-join': 'round'},
        'paint': {
          'line-color': color,
          'line-width': [
            'interpolate', ['exponential', 1.5], ['zoom'],
            8, width * 0.25, 14, width, 18, width * 5,
          ],
        },
      };

  final hasTiles = mbtilesPath != null;
  final hasText = hasTiles && glyphsDir != null;
  return jsonEncode({
    'version': 8,
    if (hasText) 'glyphs': 'file://$glyphsDir/{fontstack}/{range}.pbf',
    'sources': {
      if (hasTiles)
        'region': {'type': 'vector', 'url': 'mbtiles://$mbtilesPath'},
    },
    'layers': [
      {
        'id': 'background', 'type': 'background',
        'paint': {'background-color': bg},
      },
      if (hasTiles) ...[
        fill('landcover', 'landcover', green),
        fill('park', 'park', green),
        fill('water', 'water', water),
        {
          'id': 'waterway', 'type': 'line', 'source': 'region',
          'source-layer': 'waterway', 'paint': {'line-color': water},
        },
        fill('building', 'building', casing),
        road('road-casing', ['primary', 'secondary', 'tertiary', 'trunk'],
            casing, 6),
        road('road-minor', ['minor', 'service', 'track', 'path'], minor, 2),
        road('road-tertiary', ['tertiary'], minor, 4),
        road('road-major', ['primary', 'secondary', 'trunk'], major, 5),
        road('road-motorway', ['motorway'], motorway, 5),
      ],
      if (hasText) ...[
        {
          'id': 'road-name', 'type': 'symbol', 'source': 'region',
          'source-layer': 'transportation_name', 'minzoom': 13,
          'layout': {
            'text-field': ['get', 'name'], 'symbol-placement': 'line',
            'text-font': ['Noto Sans Regular'], 'text-size': 12,
          },
          'paint': {
            'text-color': text, 'text-halo-color': bg, 'text-halo-width': 1.5,
          },
        },
        {
          'id': 'place-name', 'type': 'symbol', 'source': 'region',
          'source-layer': 'place',
          'layout': {
            'text-field': ['get', 'name'],
            'text-font': ['Noto Sans Regular'], 'text-size': 14,
          },
          'paint': {
            'text-color': text, 'text-halo-color': bg, 'text-halo-width': 1.5,
          },
        },
      ],
    ],
  });
}
