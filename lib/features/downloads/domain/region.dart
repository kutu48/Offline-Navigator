import '../../../core/geo.dart';

final RegExp _regionId = RegExp(r'^[a-z0-9_-]{1,64}$');
final RegExp _sha256 = RegExp(r'^[0-9a-f]{64}$');

String _checkId(Object? id) {
  if (id is! String || !_regionId.hasMatch(id)) {
    throw const FormatException('region_id tidak valid');
  }
  return id;
}

/// package_metadata.json inside a region package.
class RegionManifest {
  const RegionManifest({
    required this.regionId,
    required this.name,
    required this.bounds,
    required this.version,
    required this.sizeBytes,
    required this.files,
  });

  final String regionId;
  final String name;
  final GeoBounds bounds;
  final String version;
  final int sizeBytes;
  final Map<String, String> files; // relative path -> sha256

  factory RegionManifest.fromJson(Map<String, dynamic> j) {
    for (final k in [
      'region_id', 'bounds', 'map_version', 'routing_version',
      'search_version', 'size_bytes', 'files',
    ]) {
      if (!j.containsKey(k)) throw FormatException('field hilang: $k');
    }
    final versions = {
      j['map_version'], j['routing_version'], j['search_version']
    };
    if (versions.length != 1) {
      throw const FormatException('versi map/routing/search tidak sama');
    }
    final files = (j['files'] as Map).map(
        (k, v) => MapEntry(k as String, (v as String).toLowerCase()));
    for (final prefix in ['map/', 'routing/', 'search/']) {
      if (!files.keys.any((k) => k.startsWith(prefix))) {
        throw FormatException('dataset tidak ada: $prefix');
      }
    }
    final id = _checkId(j['region_id']);
    return RegionManifest(
      regionId: id,
      name: (j['name'] as String?) ?? id,
      bounds: GeoBounds.fromList(j['bounds'] as List),
      version: j['map_version'] as String,
      sizeBytes: j['size_bytes'] as int,
      files: files,
    );
  }
}

/// One entry of the download catalog (catalog.json).
class CatalogEntry {
  const CatalogEntry({
    required this.regionId,
    required this.name,
    required this.bounds,
    required this.version,
    required this.url,
    required this.sizeBytes,
    required this.sha256,
  });

  final String regionId;
  final String name;
  final GeoBounds bounds;
  final String version;
  final Uri url;
  final int sizeBytes;
  final String sha256;

  factory CatalogEntry.fromJson(Map<String, dynamic> j, Uri base) {
    final digest = (j['sha256'] as String).toLowerCase();
    if (!_sha256.hasMatch(digest)) {
      throw const FormatException('sha256 tidak valid');
    }
    return CatalogEntry(
      regionId: _checkId(j['region_id']),
      name: j['name'] as String,
      bounds: GeoBounds.fromList(j['bounds'] as List),
      version: j['version'] as String,
      url: base.resolve(j['url'] as String),
      sizeBytes: j['size_bytes'] as int,
      sha256: digest,
    );
  }
}

class InstalledRegion {
  const InstalledRegion(this.manifest, this.directory);
  final RegionManifest manifest;
  final String directory;

  GeoBounds get bounds => manifest.bounds;
  String get mbtilesPath => '$directory/map/map.mbtiles';
  String get glyphsPath => '$directory/map/glyphs';
  String get routingTarPath => '$directory/routing/valhalla_tiles.tar';
  String get searchDbPath => '$directory/search/search.sqlite';
}
