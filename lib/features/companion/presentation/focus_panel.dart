import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/window/window_service.dart';
import '../state/session.dart';

typedef Task = ({String text, bool done});
final tasksProvider = StateProvider<List<Task>>((ref) => const []);

class FocusPanel extends ConsumerWidget {
  const FocusPanel(this.accent, {super.key});
  final Color accent;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(sessionProvider);
    final control = ref.read(sessionProvider.notifier);
    return Row(children: [
      SizedBox(
          width: 228,
          child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Container(
                    decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .06),
                        borderRadius: BorderRadius.circular(16)),
                    child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          for (final minutes in [5, 15, 25, 50, 0])
                            TextButton(
                                style: TextButton.styleFrom(
                                    minimumSize: const Size(43, 30),
                                    backgroundColor: s.minutes == minutes
                                        ? accent.withValues(alpha: .20)
                                        : Colors.transparent,
                                    disabledForegroundColor:
                                        s.minutes == minutes
                                            ? Colors.white
                                            : Colors.white38,
                                    textStyle: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600),
                                    padding: EdgeInsets.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    foregroundColor: s.minutes == minutes
                                        ? accent
                                        : Colors.white70),
                                onPressed: s.running
                                    ? null
                                    : () => control.reset(minutes),
                                child: minutes == 0
                                    ? const Tooltip(
                                        message: 'Stopwatch',
                                        child: Icon(Icons.timer_outlined,
                                            size: 18))
                                    : Text('${minutes}m')),
                        ])),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  SizedBox.square(
                      dimension: 34,
                      child: CircularProgressIndicator(
                          value: s.watch ? s.progress : 1 - s.progress,
                          color: accent,
                          backgroundColor: Colors.white12,
                          strokeCap: StrokeCap.round)),
                  const SizedBox(width: 14),
                  Text(s.done ? 'Time’s up' : s.label,
                      style: Theme.of(context)
                          .textTheme
                          .headlineMedium
                          ?.copyWith(
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [
                            FontFeature.tabularFigures()
                          ])),
                ]),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  FilledButton.icon(
                      style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: Colors.black),
                      onPressed: control.toggle,
                      icon: Icon(s.running ? Icons.pause : Icons.play_arrow,
                          size: 18),
                      label: Text(s.running
                          ? 'Pause'
                          : s.done
                              ? 'Again'
                              : s.active
                                  ? 'Resume'
                                  : 'Start')),
                  IconButton(
                      tooltip: 'Reset timer',
                      onPressed: () => control.reset(),
                      icon: const Icon(Icons.refresh, size: 19))
                ])
              ])),
      const VerticalDivider(
          width: 24, indent: 8, endIndent: 8, color: Colors.white12),
      const Expanded(child: _Tasks())
    ]);
  }
}

class _Tasks extends ConsumerStatefulWidget {
  const _Tasks();
  @override
  ConsumerState<_Tasks> createState() => _TasksState();
}

class _TasksState extends ConsumerState<_Tasks> {
  final input = TextEditingController();
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tasks = ref.watch(tasksProvider);
    void update(List<Task> list) =>
        ref.read(tasksProvider.notifier).state = list;
    void add() {
      final text = input.text.trim();
      if (text.isEmpty || tasks.length >= 50) return;
      update([(text: text, done: false), ...tasks]);
      input.clear();
    }

    return Column(children: [
      TextField(
          controller: input,
          onTap: WindowService.editText,
          maxLength: 160,
          enabled: tasks.length < 50,
          onSubmitted: (_) => add(),
          style: Theme.of(context).textTheme.bodySmall,
          decoration: InputDecoration(
              counterText: '',
              filled: true,
              fillColor: Colors.white.withValues(alpha: .06),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none),
              isDense: true,
              hintText: tasks.length >= 50
                  ? 'Task limit reached'
                  : 'Add a session task',
              suffixIcon: IconButton(
                  tooltip: 'Add task',
                  onPressed: add,
                  icon: const Icon(Icons.add, size: 17)))),
      Expanded(
          child: tasks.isEmpty
              ? const Center(
                  child: Text('Tasks clear when you quit',
                      style: TextStyle(color: Colors.white70, fontSize: 12)))
              : ListView.builder(
                  itemCount: tasks.length,
                  itemBuilder: (context, i) {
                    final task = tasks[i];
                    return Row(children: [
                      Checkbox(
                          value: task.done,
                          onChanged: (v) => update(
                              [...tasks]..[i] = (text: task.text, done: v!))),
                      Expanded(
                          child: Tooltip(
                              message: task.text,
                              child: Text(task.text,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 12,
                                      decoration: task.done
                                          ? TextDecoration.lineThrough
                                          : null)))),
                      IconButton(
                          tooltip: 'Remove task',
                          onPressed: () => update([...tasks]..removeAt(i)),
                          icon: const Icon(Icons.close, size: 15))
                    ]);
                  }))
    ]);
  }
}

class SessionBadge extends ConsumerWidget {
  const SessionBadge(this.accent, {super.key});
  final Color accent;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(sessionProvider);
    return FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(
              s.done
                  ? Icons.notifications_active
                  : s.running
                      ? Icons.timer_outlined
                      : Icons.pause,
              color: accent,
              size: 18),
          const SizedBox(width: 6),
          Text(s.done ? 'Time’s up' : s.label,
              style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  fontFeatures: [FontFeature.tabularFigures()]))
        ]));
  }
}
