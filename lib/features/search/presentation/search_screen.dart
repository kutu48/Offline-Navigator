import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/geo.dart';
import '../data/search_repository.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  List<Place> _results = const [];
  String? _error;
  String _query = '';

  void _search(String text) {
    final regions = ref.read(regionsProvider).installed;
    setState(() {
      _query = text;
      _error = regions.isEmpty ? 'Belum ada wilayah offline terpasang.' : null;
      try {
        _results = searchPlaces(regions.map((r) => r.searchDbPath), text,
            near: ref.read(locationProvider).fix?.point);
      } catch (e) {
        _results = const [];
        _error = 'Data pencarian rusak: $e';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final here = ref.watch(locationProvider).fix?.point;
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          autofocus: true,
          decoration: const InputDecoration(
              hintText: 'Nama jalan atau tempat', border: InputBorder.none),
          onChanged: _search,
        ),
      ),
      body: _error != null
          ? Center(child: Text(_error!))
          : _results.isEmpty
              ? Center(
                  child: Text(_query.isEmpty
                      ? 'Pencarian berjalan tanpa internet.'
                      : 'Tidak ditemukan.'))
              : ListView.builder(
                  itemCount: _results.length,
                  itemBuilder: (context, i) {
                    final place = _results[i];
                    return ListTile(
                      title: Text(place.name),
                      subtitle: Text([place.kind, place.subtitle]
                          .where((s) => s.isNotEmpty)
                          .join(' · ')),
                      trailing: here == null
                          ? null
                          : Text(formatDistance(distanceM(here, place.point))),
                      onTap: () {
                        ref
                            .read(navigationProvider.notifier)
                            .setDestination(place.point, place.name);
                        Navigator.pop(context);
                      },
                    );
                  },
                ),
    );
  }
}
