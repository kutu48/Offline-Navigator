import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/geo.dart';
import '../data/user_database.dart';

class PlacesScreen extends ConsumerStatefulWidget {
  const PlacesScreen({super.key});

  @override
  ConsumerState<PlacesScreen> createState() => _PlacesScreenState();
}

class _PlacesScreenState extends ConsumerState<PlacesScreen> {
  UserDatabase get _db => ref.read(appEnvProvider).db;

  Future<void> _rename(Favorite f) async {
    var name = f.name;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Ubah nama'),
        content: TextFormField(
            initialValue: name,
            autofocus: true,
            onChanged: (v) => name = v),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Batal')),
          FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Simpan')),
        ],
      ),
    );
    if (ok == true && name.trim().isNotEmpty) {
      setState(() => _db.renameFavorite(f.id, name.trim()));
    }
  }

  @override
  Widget build(BuildContext context) {
    final favorites = _db.favorites();
    final trips = _db.trips();
    final dates = MaterialLocalizations.of(context);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Tempat saya'),
          bottom: const TabBar(
              tabs: [Tab(text: 'Favorit'), Tab(text: 'Riwayat')]),
        ),
        body: TabBarView(children: [
          favorites.isEmpty
              ? const Center(
                  child: Text('Tekan lama di peta untuk menyimpan lokasi.'))
              : ListView(children: [
                  for (final f in favorites)
                    ListTile(
                      leading: const Icon(Icons.star),
                      title: Text(f.name),
                      onTap: () {
                        ref
                            .read(navigationProvider.notifier)
                            .setDestination(f.point, f.name);
                        Navigator.pop(context);
                      },
                      onLongPress: () => _rename(f),
                      trailing: IconButton(
                        tooltip: 'Hapus',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () =>
                            setState(() => _db.removeFavorite(f.id)),
                      ),
                    ),
                ]),
          trips.isEmpty
              ? const Center(child: Text('Belum ada perjalanan.'))
              : ListView(children: [
                  TextButton.icon(
                    onPressed: () => setState(_db.clearTrips),
                    icon: const Icon(Icons.delete_sweep_outlined),
                    label: const Text('Hapus semua riwayat'),
                  ),
                  for (final t in trips)
                    ListTile(
                      leading: Icon(
                          t.completed ? Icons.check_circle : Icons.cancel),
                      title: Text(t.destination),
                      subtitle: Text(
                          '${dates.formatShortDate(t.startedAt)} · '
                          '${formatDistance(t.distanceM)} · '
                          '${formatDuration(t.endedAt.difference(t.startedAt).inSeconds.toDouble())}'),
                    ),
                ]),
        ]),
      ),
    );
  }
}
