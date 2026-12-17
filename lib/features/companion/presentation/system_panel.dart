import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../state/system.dart';

class SystemPanel extends ConsumerWidget {
  const SystemPanel(this.accent, {super.key});
  final Color accent;
  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(usageProvider).when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) =>
              const Center(child: Text('System counters unavailable')),
          data: (usage) => Row(children: [
                for (final (label, value, icon) in [
                  ('Processor', usage.cpu, Icons.memory),
                  ('Memory', usage.ram, Icons.layers_outlined),
                  ('Drive ${usage.drive}', usage.disk, Icons.storage_rounded)
                ])
                  Expanded(
                      child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: .06),
                              borderRadius: BorderRadius.circular(18)),
                          child: Column(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(icon, color: accent, size: 20),
                                Text(label,
                                    style:
                                        Theme.of(context).textTheme.bodySmall),
                                Text(
                                    value == null
                                        ? '—'
                                        : '${(100 * value).round()}%',
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineSmall),
                                LinearProgressIndicator(
                                    value: value ?? 0,
                                    color: accent,
                                    backgroundColor: Colors.white12,
                                    borderRadius: BorderRadius.circular(4))
                              ])))
              ]));
}
