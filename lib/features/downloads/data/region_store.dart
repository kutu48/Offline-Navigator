import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../domain/region.dart';

const String manifestName = 'package_metadata.json';

class ScanResult {
  const ScanResult(this.installed, this.broken);
  final List<InstalledRegion> installed;
  final Map<String, String> broken; // directory name -> reason
}

Future<String> sha256OfFile(File f) async =>
    (await sha256.bind(f.openRead()).first).toString();

RegionManifest _readManifest(String dir) {
  final file = File(p.join(dir, manifestName));
  if (!file.existsSync()) throw const FormatException('manifest hilang');
  return RegionManifest.fromJson(
      jsonDecode(file.readAsStringSync()) as Map<String, dynamic>);
}

/// Full integrity check. Returns the problems found (empty when valid).
Future<List<String>> validatePackage(String dir) async {
  final RegionManifest m;
  try {
    m = _readManifest(dir);
  } catch (e) {
    return ['manifest tidak terbaca: $e'];
  }
  final errors = <String>[];
  var total = 0;
  for (final entry in m.files.entries) {
    final path = p.normalize(p.join(dir, entry.key));
    if (!p.isWithin(dir, path)) {
      errors.add('path di luar paket: ${entry.key}');
      continue;
    }
    final file = File(path);
    if (!file.existsSync()) {
      errors.add('file hilang: ${entry.key}');
      continue;
    }
    total += file.lengthSync();
    if (await sha256OfFile(file) != entry.value) {
      errors.add('checksum salah: ${entry.key}');
    }
  }
  if (total != m.sizeBytes) errors.add('ukuran paket tidak cocok');
  return errors;
}

Future<void> _extract(String zipPath, String target) async {
  final input = InputFileStream(zipPath);
  try {
    final archive = ZipDecoder().decodeStream(input);
    for (final entry in archive) {
      final out = p.normalize(p.join(target, entry.name));
      if (!p.isWithin(target, out) || entry.isSymbolicLink) {
        throw FormatException('isi zip tidak aman: ${entry.name}');
      }
      if (!entry.isFile) continue;
      Directory(p.dirname(out)).createSync(recursive: true);
      final stream = OutputFileStream(out);
      entry.writeContent(stream);
      await stream.close();
    }
  } finally {
    await input.close();
  }
}

/// Installed packages live in `<root>/<region_id>/`.
class RegionStore {
  RegionStore(this.root);
  final String root;

  /// Cheap check used at start-up: manifest readable and every file present.
  ScanResult scan() {
    final installed = <InstalledRegion>[];
    final broken = <String, String>{};
    final dir = Directory(root);
    if (!dir.existsSync()) return ScanResult(installed, broken);
    _restoreInterruptedUpdates(dir);
    for (final child in dir.listSync().whereType<Directory>()) {
      final name = p.basename(child.path);
      if (name.contains('.')) continue; // staging folders
      try {
        final m = _readManifest(child.path);
        final missing = m.files.keys
            .where((f) => !File(p.join(child.path, f)).existsSync());
        if (missing.isNotEmpty) {
          broken[name] = 'file hilang: ${missing.join(', ')}';
        } else {
          installed.add(InstalledRegion(m, child.path));
        }
      } catch (e) {
        broken[name] = '$e';
      }
    }
    return ScanResult(installed, broken);
  }

  /// If the app died mid-update, only `<id>.old` is left: put it back.
  void _restoreInterruptedUpdates(Directory dir) {
    for (final child in dir.listSync().whereType<Directory>()) {
      if (!child.path.endsWith('.old')) continue;
      final target = child.path.substring(0, child.path.length - 4);
      if (!Directory(target).existsSync()) child.renameSync(target);
    }
  }

  /// Extracts and verifies [zipPath], then swaps it in. The previous version
  /// stays in place if anything fails.
  Future<void> install(String zipPath, {String? expectedRegionId}) {
    final rootPath = root;
    return Isolate.run(() async {
      final staging = Directory(p.join(rootPath, '.staging'));
      if (staging.existsSync()) staging.deleteSync(recursive: true);
      staging.createSync(recursive: true);
      try {
        await _extract(zipPath, staging.path);
        final errors = await validatePackage(staging.path);
        if (errors.isNotEmpty) throw FormatException(errors.join('; '));
        final id = _readManifest(staging.path).regionId;
        if (expectedRegionId != null && id != expectedRegionId) {
          throw const FormatException('isi paket bukan wilayah yang diminta');
        }
        final target = Directory(p.join(rootPath, id));
        final old = Directory('${target.path}.old');
        if (old.existsSync()) old.deleteSync(recursive: true);
        if (target.existsSync()) target.renameSync(old.path);
        staging.renameSync(target.path);
        if (old.existsSync()) old.deleteSync(recursive: true);
      } finally {
        if (staging.existsSync()) staging.deleteSync(recursive: true);
      }
    });
  }

  void delete(String directoryName) {
    final target = p.normalize(p.join(root, directoryName));
    if (!p.isWithin(root, target)) return;
    final dir = Directory(target);
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  }
}
