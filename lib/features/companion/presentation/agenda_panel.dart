import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/window/window_service.dart';
import '../state/agenda.dart';
import '../state/stash.dart';

class AgendaPanel extends ConsumerStatefulWidget {
  const AgendaPanel({super.key});
  @override
  ConsumerState<AgendaPanel> createState() => _AgendaPanelState();
}

class _AgendaPanelState extends ConsumerState<AgendaPanel> {
  final input = TextEditingController();
  DateTime day = DateTime.now();
  String? message;
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  void add() {
    final match =
        RegExp(r'^(\d{1,2}):(\d{2})\s+(.+)$').firstMatch(input.text.trim());
    if (match != null) {
      final h = int.parse(match[1]!);
      final m = int.parse(match[2]!);
      final at = DateTime(day.year, day.month, day.day, h, m);
      if (h < 24 &&
          m < 60 &&
          ref.read(agendaProvider.notifier).add((at: at, title: match[3]!))) {
        input.clear();
        setState(() => message = null);
        return;
      }
    }
    setState(() => message = 'Use a new future time, e.g. 16:30 Review');
  }

  @override
  Widget build(BuildContext context) {
    final locale = MaterialLocalizations.of(context);
    final events = ref.watch(agendaProvider);
    final due = ref.watch(dueProvider);
    final visible =
        events.where((e) => DateUtils.isSameDay(day, e.at)).toList();
    final calendars = ref
        .watch(shelfProvider)
        .where((e) => e.text.toLowerCase().endsWith('.ics'));
    void select(DateTime value) => setState(() {
          day = value;
          message = null;
        });
    return Row(children: [
      SizedBox(
          width: 225,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Row(children: [
              IconButton(
                  tooltip: 'Previous day',
                  onPressed: () => select(DateUtils.addDaysToDate(day, -1)),
                  icon: const Icon(Icons.chevron_left)),
              Expanded(
                  child: TextButton(
                      onPressed: () => select(DateTime.now()),
                      child: Text(locale.formatMediumDate(day),
                          maxLines: 1, overflow: TextOverflow.ellipsis))),
              IconButton(
                  tooltip: 'Next day',
                  onPressed: () => select(DateUtils.addDaysToDate(day, 1)),
                  icon: const Icon(Icons.chevron_right))
            ]),
            TextField(
                controller: input,
                onTap: WindowService.editText,
                onSubmitted: (_) => add(),
                maxLength: 120,
                style: Theme.of(context).textTheme.bodySmall,
                decoration: InputDecoration(
                    hintText: '16:30 Team sync',
                    counterText: '',
                    isDense: true,
                    filled: true,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none),
                    suffixIcon: IconButton(
                        tooltip: 'Add reminder',
                        onPressed: add,
                        icon: const Icon(Icons.add_alarm, size: 18)))),
            if (message != null)
              Text(message!,
                  style: Theme.of(context).textTheme.bodySmall, maxLines: 2)
            else if (calendars.isNotEmpty)
              TextButton(
                  onPressed: () async {
                    try {
                      final count = await ref
                          .read(agendaProvider.notifier)
                          .importFile(calendars.first.text);
                      if (mounted) {
                        setState(() {
                          message = 'Added $count upcoming events';
                          if (count > 0) {
                            day = ref.read(agendaProvider).first.at;
                          }
                        });
                      }
                    } catch (_) {
                      if (mounted) {
                        setState(() => message = 'Cannot read calendar');
                      }
                    }
                  },
                  child: Text(
                      'Import ${calendars.first.text.split(RegExp(r'[/\\]')).last}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis))
            else
              const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text('Or drop an .ics file on the shelf',
                      style: TextStyle(fontSize: 12, color: Colors.white70)))
          ])),
      const VerticalDivider(
          width: 24, indent: 8, endIndent: 8, color: Colors.white12),
      Expanded(
          child: Column(children: [
        if (due != null && !DateUtils.isSameDay(day, due.at))
          TextButton(
              onPressed: () => select(due.at),
              child: const Text('Show overdue reminder')),
        Expanded(
            child: visible.isEmpty
                ? Center(
                    child: events.isEmpty
                        ? const Text('No reminders this session',
                            style:
                                TextStyle(fontSize: 13, color: Colors.white70))
                        : TextButton(
                            onPressed: () => select(events.first.at),
                            child: Text(
                                'Show ${locale.formatMediumDate(events.first.at)}')))
                : ListView(children: [
                    for (final event in visible)
                      Row(children: [
                        Text(
                            locale.formatTimeOfDay(
                                TimeOfDay.fromDateTime(event.at),
                                alwaysUse24HourFormat: true),
                            style: TextStyle(
                                fontSize: 13,
                                color: event.at.isAfter(DateTime.now())
                                    ? Colors.white70
                                    : Theme.of(context).colorScheme.primary)),
                        const SizedBox(width: 10),
                        Expanded(
                            child: Tooltip(
                                message: event.title,
                                child: Text(event.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 13)))),
                        IconButton(
                            tooltip: 'Dismiss reminder',
                            onPressed: () =>
                                ref.read(agendaProvider.notifier).remove(event),
                            icon: const Icon(Icons.done, size: 18))
                      ])
                  ]))
      ]))
    ]);
  }
}
