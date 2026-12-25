import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../data/downloader.dart';
import '../domain/region.dart';

enum DownloadPhase { running, paused, installing, failed }

class DownloadState {
  const DownloadState(this.phase, this.received, this.total, [this.error]);
  final DownloadPhase phase;
  final int received;
  final int total;
  final String? error;
}

/// Lives outside the screen so downloads survive navigating away.
class DownloadsController extends Notifier<Map<String, DownloadState>> {
  final Map<String, PackageDownload> _active = {};

  @override
  Map<String, DownloadState> build() => const {};

  void _put(String id, DownloadState? value) {
    final next = {...state};
    value == null ? next.remove(id) : next[id] = value;
    state = next;
  }

  void pause(String id) => _active[id]?.pause();

  Future<void> start(CatalogEntry entry) async {
    final id = entry.regionId;
    final phase = state[id]?.phase;
    if (phase == DownloadPhase.running || phase == DownloadPhase.installing) {
      return;
    }
    final env = ref.read(appEnvProvider);
    final download = _active[id] = PackageDownload(entry, env.downloadsDir);
    var received = state[id]?.received ?? 0;
    final total = entry.sizeBytes;
    var shown = DateTime.fromMillisecondsSinceEpoch(0);
    _put(id, DownloadState(DownloadPhase.running, received, total));
    try {
      final zip = await download.run((done, _) {
        received = done;
        final now = DateTime.now();
        if (now.difference(shown).inMilliseconds < 250) return;
        shown = now;
        _put(id, DownloadState(DownloadPhase.running, done, total));
      });
      if (zip == null) {
        _put(id, DownloadState(DownloadPhase.paused, received, total));
        return;
      }
      // Installing is one at a time: all installs share one staging folder.
      _put(id, DownloadState(DownloadPhase.installing, total, total));
      await (_installing = _installing
          .catchError((_) {})
          .then((_) => env.store.install(zip.path, expectedRegionId: id)));
      await zip.delete();
      ref.read(regionsProvider.notifier).refresh();
      _put(id, null);
    } catch (e) {
      _put(id, DownloadState(DownloadPhase.failed, received, total, '$e'));
    } finally {
      _active.remove(id);
    }
  }

  Future<void> _installing = Future.value();
}

final downloadsProvider =
    NotifierProvider<DownloadsController, Map<String, DownloadState>>(
        DownloadsController.new);

String _megabytes(int bytes) => '${(bytes / 1e6).toStringAsFixed(1)} MB';

class RegionsScreen extends ConsumerStatefulWidget {
  const RegionsScreen({super.key});

  @override
  ConsumerState<RegionsScreen> createState() => _RegionsScreenState();
}

class _RegionsScreenState extends ConsumerState<RegionsScreen> {
  late final _url =
      TextEditingController(text: ref.read(settingsProvider).catalogUrl);
  List<CatalogEntry> _catalog = const [];
  String? _error;
  bool _loading = false;

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final url = Uri.tryParse(_url.text.trim());
    if (url == null || !url.hasScheme || url.host.isEmpty) {
      setState(() => _error = 'Alamat katalog tidak valid.');
      return;
    }
    ref.read(settingsProvider.notifier).set(
        ref.read(settingsProvider).copyWith(catalogUrl: url.toString()));
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final catalog = await fetchCatalog(url);
      if (mounted) setState(() => _catalog = catalog);
    } catch (e) {
      if (mounted) setState(() => _error = 'Katalog gagal dimuat: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _delete(String directory, String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text('Hapus $name?'),
        content: const Text('Peta, rute, dan pencarian wilayah ini hilang '
            'sampai diunduh lagi.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Batal')),
          FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Hapus')),
        ],
      ),
    );
    if (ok != true) return;
    ref.read(appEnvProvider).store.delete(directory);
    ref.read(regionsProvider.notifier).refresh();
  }

  @override
  Widget build(BuildContext context) {
    final scan = ref.watch(regionsProvider);
    final downloads = ref.watch(downloadsProvider);
    final installed = {
      for (final r in scan.installed) r.manifest.regionId: r.manifest
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Peta offline')),
      body: ListView(padding: const EdgeInsets.all(8), children: [
        const ListTile(title: Text('Terpasang')),
        for (final r in scan.installed)
          ListTile(
            leading: const Icon(Icons.map),
            title: Text(r.manifest.name),
            subtitle: Text('versi ${r.manifest.version} · '
                '${_megabytes(r.manifest.sizeBytes)}'),
            trailing: IconButton(
              tooltip: 'Hapus',
              icon: const Icon(Icons.delete_outline),
              onPressed: () =>
                  _delete(r.manifest.regionId, r.manifest.name),
            ),
          ),
        for (final broken in scan.broken.entries)
          ListTile(
            leading: const Icon(Icons.error_outline),
            title: Text('${broken.key} rusak'),
            subtitle: Text(broken.value),
            trailing: IconButton(
              tooltip: 'Hapus',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _delete(broken.key, broken.key),
            ),
          ),
        const Divider(),
        TextField(
          controller: _url,
          keyboardType: TextInputType.url,
          decoration: InputDecoration(
            labelText: 'Alamat katalog (catalog.json)',
            suffixIcon: IconButton(
                tooltip: 'Muat', icon: const Icon(Icons.refresh),
                onPressed: _load),
          ),
          onSubmitted: (_) => _load(),
        ),
        if (_loading) const LinearProgressIndicator(),
        if (_error != null) ListTile(title: Text(_error!)),
        for (final e in _catalog)
          _CatalogTile(e, installed[e.regionId]?.version,
              downloads[e.regionId]),
      ]),
    );
  }
}

class _CatalogTile extends ConsumerWidget {
  const _CatalogTile(this.entry, this.installedVersion, this.download);
  final CatalogEntry entry;
  final String? installedVersion;
  final DownloadState? download;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(downloadsProvider.notifier);
    final d = download;
    final current = installedVersion == entry.version;
    return ListTile(
      title: Text(entry.name),
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${_megabytes(entry.sizeBytes)} · versi ${entry.version}'),
        if (d != null) ...[
          LinearProgressIndicator(
              value: d.phase == DownloadPhase.installing
                  ? null
                  : d.received / d.total),
          Text(switch (d.phase) {
            DownloadPhase.running =>
              '${_megabytes(d.received)} dari ${_megabytes(d.total)}',
            DownloadPhase.paused => 'Dijeda',
            DownloadPhase.installing => 'Memeriksa dan memasang...',
            DownloadPhase.failed => d.error ?? 'Gagal',
          }),
        ],
      ]),
      trailing: switch (d?.phase) {
        DownloadPhase.running => IconButton(
            tooltip: 'Jeda',
            icon: const Icon(Icons.pause),
            onPressed: () => controller.pause(entry.regionId)),
        DownloadPhase.installing => null,
        DownloadPhase.paused || DownloadPhase.failed => IconButton(
            tooltip: 'Lanjutkan',
            icon: const Icon(Icons.play_arrow),
            onPressed: () => unawaited(controller.start(entry))),
        null => current
            ? const Icon(Icons.check)
            : FilledButton(
                onPressed: () => unawaited(controller.start(entry)),
                child: Text(installedVersion == null ? 'Unduh' : 'Perbarui')),
      },
    );
  }
}
