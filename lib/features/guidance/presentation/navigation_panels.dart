import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/geo.dart';
import '../../routing/domain/route_models.dart';
import '../domain/instructions.dart';
import '../domain/route_tracker.dart';

/// Next turn, shown at the top while navigating.
class GuidanceBanner extends ConsumerWidget {
  const GuidanceBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = ref.watch(navigationProvider.select((s) => s.guidance));
    final next = g?.next;
    final text = g == null
        ? 'Menunggu sinyal GPS...'
        : g.arrived
            ? 'Anda telah sampai'
            : g.offRoute
                ? 'Di luar jalur'
                : next == null
                    ? 'Ikuti jalan'
                    : instructionText(next);
    return Card(
      color: Theme.of(context).colorScheme.primaryContainer,
      child: ListTile(
        leading: const Icon(Icons.navigation, size: 36),
        title: Text(text, style: Theme.of(context).textTheme.titleLarge),
        subtitle: g == null || g.arrived || g.offRoute
            ? null
            : Text(formatDistance(g.distanceToNextM),
                style: Theme.of(context).textTheme.headlineSmall),
      ),
    );
  }
}

/// Route choice before departure; arrival summary and controls while driving.
class RoutePanel extends ConsumerWidget {
  const RoutePanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nav = ref.watch(navigationProvider);
    final controller = ref.read(navigationProvider.notifier);
    final settings = ref.watch(settingsProvider);
    if (nav.destination == null) return const SizedBox.shrink();

    final route = nav.route;
    final g = nav.guidance;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(nav.destinationName,
                maxLines: 1, overflow: TextOverflow.ellipsis),
            if (nav.busy) const LinearProgressIndicator(),
            if (nav.message != null)
              Text(nav.message!,
                  style:
                      TextStyle(color: Theme.of(context).colorScheme.error)),
            if (!nav.guiding && nav.routes.length > 1)
              Wrap(spacing: 8, children: [
                for (var i = 0; i < nav.routes.length; i++)
                  ChoiceChip(
                    label: Text('${formatDuration(nav.routes[i].timeS)} · '
                        '${formatDistance(nav.routes[i].lengthM)}'),
                    selected: i == nav.selected,
                    onSelected: (_) => controller.select(i),
                  ),
              ]),
            if (route != null) _summary(context, nav.guiding, g, route),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              if (nav.guiding) ...[
                IconButton(
                  tooltip: 'Suara',
                  icon: Icon(settings.voiceEnabled
                      ? Icons.volume_up
                      : Icons.volume_off),
                  onPressed: () => ref.read(settingsProvider.notifier).set(
                      settings.copyWith(
                          voiceEnabled: !settings.voiceEnabled)),
                ),
                FilledButton(
                  onPressed: () =>
                      controller.stop(arrived: g?.arrived ?? false),
                  child: Text((g?.arrived ?? false) ? 'Selesai' : 'Keluar'),
                ),
              ] else ...[
                TextButton(
                    onPressed: controller.stop, child: const Text('Batal')),
                if (route == null && !nav.busy)
                  TextButton(
                      onPressed: controller.calculate,
                      child: const Text('Coba lagi')),
                FilledButton.icon(
                  onPressed: route == null || nav.origin != null
                      ? null
                      : controller.startGuidance,
                  icon: const Icon(Icons.navigation),
                  label: const Text('Mulai'),
                ),
              ],
            ]),
          ],
        ),
      ),
    );
  }

  Widget _summary(
      BuildContext context, bool guiding, GuidanceState? g, RoutePlan route) {
    final double meters = guiding && g != null ? g.remainingM : route.lengthM;
    final double seconds = guiding && g != null ? g.remainingS : route.timeS;
    final eta = TimeOfDay.fromDateTime(
        DateTime.now().add(Duration(seconds: seconds.round())));
    return Text(
      '${formatDistance(meters)} · ${formatDuration(seconds)} · '
      'tiba ${eta.format(context)}',
      style: Theme.of(context).textTheme.titleMedium,
    );
  }
}
