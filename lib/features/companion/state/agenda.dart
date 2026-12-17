import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef Appointment = ({DateTime at, String title});

/// Import only unambiguous timed events. Never open URLs or resolve attachments.
List<Appointment> readCalendar(String source) {
  final events = <Appointment>[];
  final unfolded = source.replaceAll(RegExp(r'\r?\n[ \t]'), '');
  for (final block in unfolded.split('BEGIN:VEVENT').skip(1)) {
    if (!block.contains('END:VEVENT')) continue;
    final lines = const LineSplitter().convert(block.split('END:VEVENT').first);
    if (lines.any((line) =>
        line.startsWith('RRULE:') ||
        line.startsWith('RECURRENCE-ID') ||
        line == 'STATUS:CANCELLED')) {
      continue;
    }
    final start = lines
        .where((l) =>
            l.startsWith('DTSTART:') ||
            l.startsWith('DTSTART;VALUE=DATE-TIME:'))
        .firstOrNull;
    final summary = lines.where((l) => l.startsWith('SUMMARY:')).firstOrNull;
    if (start == null || summary == null) continue;
    final raw = start.split(':').last;
    if (!RegExp(r'^\d{8}T\d{6}Z?$').hasMatch(raw)) continue;
    final when = DateTime.tryParse(raw);
    final title = summary
        .substring(8)
        .replaceAll(r'\,', ',')
        .replaceAll(r'\n', ' ')
        .trim();
    if (when == null || title.isEmpty || title.length > 200) continue;
    events.add((at: when.toLocal(), title: title));
    if (events.length >= 500) break;
  }
  return events;
}

class Agenda extends StateNotifier<List<Appointment>> {
  Agenda({DateTime Function()? now})
      : _now = now ?? DateTime.now,
        super(const []);
  final DateTime Function() _now;
  Timer? _timer;

  bool add(Appointment event) {
    if (!event.at.isAfter(_now()) ||
        state.contains(event) ||
        state.length >= 100 ||
        event.title.trim().isEmpty) {
      return false;
    }
    state = [...state, event]..sort((a, b) => a.at.compareTo(b.at));
    _schedule();
    return true;
  }

  Future<int> importFile(String path) async {
    final file = File(path);
    if (!path.toLowerCase().endsWith('.ics') ||
        await file.length() > 1024 * 1024) {
      return 0;
    }
    final source =
        await file.openRead(0, 1024 * 1024).transform(utf8.decoder).join();
    if (!mounted) return 0;
    return readCalendar(source).where(add).length;
  }

  void remove(Appointment event) {
    state = state.where((e) => e != event).toList();
    _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    final now = _now();
    final next = state.where((e) => e.at.isAfter(now)).firstOrNull;
    if (next == null) return;
    final wait = next.at.difference(now);
    _timer = Timer(
        wait > const Duration(hours: 12) ? const Duration(hours: 12) : wait,
        () {
      state = [...state];
      _schedule();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

final agendaProvider =
    StateNotifierProvider<Agenda, List<Appointment>>((ref) => Agenda());
final dueProvider = Provider<Appointment?>((ref) {
  final first = ref.watch(agendaProvider).firstOrNull;
  return first != null && !first.at.isAfter(DateTime.now()) ? first : null;
});
