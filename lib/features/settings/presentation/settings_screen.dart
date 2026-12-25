import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../../app/providers.dart';
import '../../downloads/presentation/regions_screen.dart';
import '../../routing/domain/route_models.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    void set(Settings v) => ref.read(settingsProvider.notifier).set(v);
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(children: [
        ListTile(
          title: const Text('Preferensi rute'),
          trailing: DropdownButton<RouteProfile>(
            value: s.profile,
            items: [
              for (final p in RouteProfile.values)
                DropdownMenuItem(value: p, child: Text(p.label)),
            ],
            onChanged: (p) => set(s.copyWith(profile: p)),
          ),
        ),
        SwitchListTile(
          title: const Text('Hindari jalan kecil'),
          subtitle: const Text('Diberi penalti, tetap dipakai bila perlu'),
          value: s.avoidSmallRoads,
          onChanged: (v) => set(s.copyWith(avoidSmallRoads: v)),
        ),
        SwitchListTile(
          title: const Text('Panduan suara (Bahasa Indonesia)'),
          value: s.voiceEnabled,
          onChanged: (v) => set(s.copyWith(voiceEnabled: v)),
        ),
        ListTile(
          title: const Text('Volume suara'),
          subtitle: Slider(
              value: s.voiceVolume,
              onChanged: (v) => set(s.copyWith(voiceVolume: v))),
        ),
        SwitchListTile(
          title: const Text('Kecepatan dalam mph'),
          value: s.useMph,
          onChanged: (v) => set(s.copyWith(useMph: v)),
        ),
        ListTile(
          title: const Text('Tampilan'),
          trailing: DropdownButton<MapAppearance>(
            value: s.appearance,
            items: const [
              DropdownMenuItem(
                  value: MapAppearance.system, child: Text('Ikuti HP')),
              DropdownMenuItem(value: MapAppearance.day, child: Text('Siang')),
              DropdownMenuItem(
                  value: MapAppearance.night, child: Text('Malam')),
            ],
            onChanged: (v) => set(s.copyWith(appearance: v)),
          ),
        ),
        ListTile(
          title: const Text('Pengaturan GPS HP'),
          onTap: Geolocator.openLocationSettings,
        ),
        ListTile(
          title: const Text('Kelola penyimpanan peta'),
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => const RegionsScreen())),
        ),
      ]),
    );
  }
}
