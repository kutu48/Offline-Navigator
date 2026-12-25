import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

import 'app/providers.dart';
import 'features/downloads/data/region_store.dart';
import 'features/map/presentation/map_screen.dart';
import 'features/user_data/data/user_database.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final support = await getApplicationSupportDirectory();
  final env = AppEnv(
    UserDatabase(sqlite3.open(p.join(support.path, 'user.sqlite'))),
    RegionStore(p.join(support.path, 'regions')),
    p.join(support.path, 'downloads'),
  );
  runApp(ProviderScope(
    overrides: [appEnvProvider.overrideWithValue(env)],
    child: const OfflineNavigatorApp(),
  ));
}

class OfflineNavigatorApp extends ConsumerWidget {
  const OfflineNavigatorApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appearance =
        ref.watch(settingsProvider.select((s) => s.appearance));
    ThemeData theme(Brightness b) => ThemeData(
        colorSchemeSeed: const Color(0xFF00695C),
        brightness: b,
        useMaterial3: true);
    return MaterialApp(
      title: 'Offline Navigator',
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
      themeMode: switch (appearance) {
        MapAppearance.system => ThemeMode.system,
        MapAppearance.day => ThemeMode.light,
        MapAppearance.night => ThemeMode.dark,
      },
      home: const MapScreen(),
    );
  }
}
