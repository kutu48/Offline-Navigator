import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../domain/region.dart';
import 'region_store.dart';

Future<List<CatalogEntry>> fetchCatalog(Uri url) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final response = await (await client.getUrl(url)).close();
    if (response.statusCode != 200) {
      throw HttpException('server menjawab ${response.statusCode}', uri: url);
    }
    final json = jsonDecode(await utf8.decodeStream(response)) as Map;
    return [
      for (final r in json['regions'] as List)
        CatalogEntry.fromJson(r as Map<String, dynamic>, url),
    ];
  } finally {
    client.close(force: true);
  }
}

/// A resumable download. [pause] keeps the partial file; calling [run] on a new
/// instance continues from it.
class PackageDownload {
  PackageDownload(this.entry, this.directory);
  final CatalogEntry entry;
  final String directory;

  bool _paused = false;
  HttpClient? _client;

  // The digest is in the name so parts of two versions are never mixed.
  File get partFile => File(
      '$directory/${entry.regionId}-${entry.sha256.substring(0, 12)}.zip.part');

  void pause() {
    _paused = true;
    _client?.close(force: true);
  }

  /// Returns the verified zip, or null when paused.
  Future<File?> run(void Function(int received, int total) onProgress) async {
    _paused = false;
    await Directory(directory).create(recursive: true);
    final part = partFile;
    var have = await part.exists() ? await part.length() : 0;
    if (have > entry.sizeBytes) {
      await part.delete();
      have = 0;
    }
    if (have < entry.sizeBytes) {
      final client = _client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 15);
      IOSink? sink;
      try {
        final request = await client.getUrl(entry.url);
        if (have > 0) request.headers.set('range', 'bytes=$have-');
        final response = await request.close();
        if (response.statusCode == 200) {
          have = 0; // server ignored the range: start over
        } else if (response.statusCode != 206) {
          throw HttpException('server menjawab ${response.statusCode}',
              uri: entry.url);
        }
        sink = part.openWrite(
            mode: have > 0 ? FileMode.append : FileMode.write);
        await sink.addStream(response.map((chunk) {
          have += chunk.length;
          onProgress(have, entry.sizeBytes);
          return chunk;
        }));
      } catch (_) {
        if (_paused) return null;
        rethrow;
      } finally {
        // A broken stream makes close() fail again; the size check below
        // still catches an incomplete file.
        await sink?.close().catchError((_) {});
        client.close(force: true);
      }
    }
    if (_paused) return null;
    if (await part.length() != entry.sizeBytes) {
      throw const HttpException('unduhan terputus, coba lanjutkan');
    }
    if (await sha256OfFile(part) != entry.sha256) {
      await part.delete();
      throw const FormatException('checksum unduhan salah, file dihapus');
    }
    return part;
  }
}
