import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_navigator/core/geo.dart';
import 'package:offline_navigator/features/downloads/data/downloader.dart';
import 'package:offline_navigator/features/downloads/data/region_store.dart';
import 'package:offline_navigator/features/downloads/domain/region.dart';
import 'package:offline_navigator/features/search/data/search_repository.dart';
import 'package:offline_navigator/features/user_data/data/user_database.dart';
import 'package:sqlite3/sqlite3.dart';

/// A small but structurally complete region package.
List<int> _packageZip({String version = '1', bool corrupt = false}) {
  final files = {
    'map/map.mbtiles': utf8.encode('tiles $version'),
    'routing/valhalla_tiles.tar': utf8.encode('graph'),
    'search/search.sqlite': utf8.encode('index'),
  };
  final manifest = {
    'region_id': 'banten',
    'name': 'Banten',
    'bounds': [105.0, -7.1, 106.8, -5.8],
    'map_version': version,
    'routing_version': version,
    'search_version': version,
    'size_bytes': files.values.fold<int>(0, (s, f) => s + f.length),
    'files': files.map((k, v) => MapEntry(k, '${sha256.convert(v)}')),
  };
  final archive = Archive();
  void add(String name, List<int> bytes) =>
      archive.addFile(ArchiveFile(name, bytes.length, bytes));
  add(manifestName, utf8.encode(jsonEncode(manifest)));
  files.forEach(
      (k, v) => add(k, corrupt && k.startsWith('map') ? [...v, 0] : v));
  return ZipEncoder().encode(archive);
}

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('nav_test'));
  tearDown(() => tmp.deleteSync(recursive: true));

  String zip(List<int> bytes) =>
      (File('${tmp.path}/p.zip')..writeAsBytesSync(bytes)).path;

  test('installs, keeps old version on a bad update, deletes', () async {
    final store = RegionStore('${tmp.path}/regions');
    await store.install(zip(_packageZip()));
    expect(store.scan().installed.single.manifest.version, '1');

    await expectLater(
        store.install(zip(_packageZip(version: '2', corrupt: true))),
        throwsFormatException);
    expect(store.scan().installed.single.manifest.version, '1');

    await store.install(zip(_packageZip(version: '2')));
    final region = store.scan().installed.single;
    expect(region.manifest.version, '2');

    File(region.mbtilesPath).deleteSync();
    expect(store.scan().broken['banten'], contains('file hilang'));
    store.delete('banten');
    expect(store.scan().broken, isEmpty);
  });

  test('rejects zip entries that escape the package folder', () async {
    final archive = Archive()..addFile(ArchiveFile('../evil.txt', 1, [1]));
    final store = RegionStore('${tmp.path}/regions');
    await expectLater(store.install(zip(ZipEncoder().encode(archive))),
        throwsFormatException);
    expect(File('${tmp.path}/regions/evil.txt').existsSync(), isFalse);
  });

  test('download resumes from the partial file and checks the digest',
      () async {
    final bytes = List<int>.generate(5000, (i) => i % 251);
    String? range;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      range = request.headers.value('range');
      final from = range == null ? 0 : int.parse(range!.split(RegExp('[=-]'))[1]);
      request.response.statusCode = range == null ? 200 : 206;
      request.response.add(bytes.sublist(from));
      await request.response.close();
    });
    addTearDown(() => server.close(force: true));

    final entry = CatalogEntry(
        regionId: 'banten',
        name: 'Banten',
        bounds: const GeoBounds(105, -7, 106, -6),
        version: '1',
        url: Uri.parse('http://127.0.0.1:${server.port}/banten.zip'),
        sizeBytes: bytes.length,
        sha256: '${sha256.convert(bytes)}');
    final download = PackageDownload(entry, '${tmp.path}/dl');
    Directory('${tmp.path}/dl').createSync();
    download.partFile.writeAsBytesSync(bytes.sublist(0, 2000));

    final file = await download.run((_, _) {});
    expect(range, 'bytes=2000-');
    expect(file!.readAsBytesSync(), bytes);

    file.writeAsBytesSync(List.filled(bytes.length, 0));
    await expectLater(download.run((_, _) {}), throwsFormatException);
    expect(file.existsSync(), isFalse);
  });

  test('offline search with FTS5, abbreviations and distance order', () {
    final path = '${tmp.path}/search.sqlite';
    final db = sqlite3.open(path);
    db.execute('''
      CREATE TABLE places(id INTEGER PRIMARY KEY, name TEXT, kind TEXT,
        subtitle TEXT, lat REAL, lon REAL);
      CREATE VIRTUAL TABLE places_fts USING fts5(name, subtitle,
        content='places', content_rowid='id',
        tokenize='unicode61 remove_diacritics 2');
      INSERT INTO places VALUES
        (1, 'Jalan Merdeka', 'jalan', 'Serang', -6.11, 106.15),
        (2, 'Jalan Merdeka', 'jalan', 'Tangerang', -6.17, 106.63),
        (3, 'Masjid Agung', 'masjid', 'Serang', -6.12, 106.15);
      INSERT INTO places_fts(places_fts) VALUES('rebuild');
    ''');
    db.close();
    final found = searchPlaces([path], 'jl merde',
        near: const GeoPoint(-6.17, 106.62));
    expect(found.map((p) => p.subtitle), ['Tangerang', 'Serang']);
    expect(searchPlaces([path], '"; DROP TABLE places; --'), isEmpty);
    expect(searchPlaces([path], '   '), isEmpty);
  });

  test('favorites, trips and settings persist', () {
    final path = '${tmp.path}/user.sqlite';
    var db = UserDatabase(sqlite3.open(path));
    db.addFavorite('Rumah', const GeoPoint(-6.1, 106.1));
    db.addTrip(DateTime(2026), DateTime(2026, 1, 1, 0, 10), 'Kantor', 4200,
        true);
    db.setSetting('profile', 'easy');
    db.setSetting('profile', 'mainRoad');
    db.close();
    db = UserDatabase(sqlite3.open(path));
    expect(db.favorites().single.name, 'Rumah');
    expect(db.trips().single.distanceM, 4200);
    expect(db.setting('profile'), 'mainRoad');
    db.clearTrips();
    expect(db.trips(), isEmpty);
    db.close();
  });

  test('catalog entry rejects unsafe ids', () {
    expect(
        () => CatalogEntry.fromJson({
              'region_id': '../x',
              'name': 'x',
              'bounds': [105, -7, 106, -6],
              'version': '1',
              'url': 'x.zip',
              'size_bytes': 1,
              'sha256': 'a' * 64,
            }, Uri.parse('http://host/catalog.json')),
        throwsFormatException);
  });
}
