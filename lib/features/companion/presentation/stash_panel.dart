import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/window/window_service.dart';
import '../state/stash.dart';

class StashPanel extends ConsumerStatefulWidget {
  const StashPanel({super.key, required this.files});
  final bool files;
  @override
  ConsumerState<StashPanel> createState() => _StashPanelState();
}

class _StashPanelState extends ConsumerState<StashPanel> {
  String query = '';
  String? notice;
  Timer? timer;
  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  void report(String text) {
    if (!mounted) return;
    timer?.cancel();
    setState(() => notice = text);
    timer =
        Timer(const Duration(seconds: 2), () => setState(() => notice = null));
  }

  Future<void> save() async {
    report(await ref.read(clipsProvider.notifier).capture());
  }

  Future<void> copy(Item item) async {
    try {
      if (item.image != null) {
        if (!await WindowService.copyImage(item.image!)) {
          report('Copy failed');
          return;
        }
      } else {
        await Clipboard.setData(ClipboardData(text: item.text));
      }
      report('Copied');
    } catch (_) {
      report('Copy failed');
    }
  }

  @override
  Widget build(BuildContext context) {
    final files = widget.files;
    final provider = files ? shelfProvider : clipsProvider;
    final entries = ref.watch(provider);
    final stash = ref.read(provider.notifier);
    final visible =
        entries.where((e) => e.text.toLowerCase().contains(query)).toList();
    return Column(children: [
      Row(children: [
        Expanded(
            child: TextField(
                onTap: WindowService.editText,
                onChanged: (v) => setState(() => query = v.toLowerCase()),
                style: Theme.of(context).textTheme.bodySmall,
                decoration: InputDecoration(
                    isDense: true,
                    prefixIcon: const Icon(Icons.search, size: 16),
                    hintText: files ? 'Find a file' : 'Search saved text',
                    border: InputBorder.none))),
        if (!files && ref.watch(monitorProvider))
          const Tooltip(
              message: 'Automatic history is on',
              child: Icon(Icons.radio_button_checked,
                  size: 14, color: Colors.greenAccent)),
        Text(notice ?? '${entries.length} / ${stash.limit}',
            style: Theme.of(context).textTheme.bodySmall),
        if (!files)
          TextButton(onPressed: save, child: const Text('Save clipboard')),
        IconButton(
            tooltip: 'Clear unpinned',
            onPressed: entries.any((e) => !e.pinned) ? stash.clear : null,
            icon: const Icon(Icons.clear_all, size: 19))
      ]),
      Expanded(
          child: visible.isEmpty
              ? Center(
                  child: Text(
                      entries.isNotEmpty
                          ? 'No matches'
                          : files
                              ? 'Drop files on the notch. Drag them out to copy.'
                              : ref.watch(monitorProvider)
                                  ? 'Waiting for copied text or images'
                                  : 'Save text or images here. Automatic history is off.',
                      style: Theme.of(context).textTheme.bodySmall))
              : ListView.builder(
                  itemCount: visible.length,
                  itemBuilder: (context, i) {
                    final item = visible[i];
                    final title = files
                        ? item.text.split(RegExp(r'[/\\]')).last
                        : item.text;
                    return Row(children: [
                      Expanded(
                          child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onPanStart: !files
                                  ? null
                                  : (_) async {
                                      if (!await WindowService.dragCopy(
                                          item.text)) {
                                        report('File unavailable');
                                      }
                                    },
                              onTap: () => copy(item),
                              child: MouseRegion(
                                  cursor: files
                                      ? SystemMouseCursors.grab
                                      : SystemMouseCursors.click,
                                  child: Row(children: [
                                    if (item.image != null)
                                      Image.memory(bitmapPreview(item.image!),
                                          width: 36,
                                          height: 32,
                                          cacheWidth: 72,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) =>
                                              const Icon(Icons.image_outlined))
                                    else
                                      Icon(
                                          files
                                              ? Icons.insert_drive_file_outlined
                                              : Icons.notes,
                                          size: 18,
                                          color: Colors.white54),
                                    const SizedBox(width: 10),
                                    Expanded(
                                        child: Tooltip(
                                            message: item.text.length > 200
                                                ? item.text.substring(0, 200)
                                                : item.text,
                                            child: Text(title,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodySmall)))
                                  ])))),
                      IconButton(
                          tooltip: files
                              ? 'Copy path'
                              : item.image != null
                                  ? 'Copy image'
                                  : 'Copy text',
                          onPressed: () => copy(item),
                          icon: const Icon(Icons.copy, size: 16)),
                      IconButton(
                          tooltip: item.pinned ? 'Unpin' : 'Pin',
                          onPressed: () => stash.pin(item),
                          icon: Icon(
                              item.pinned
                                  ? Icons.push_pin
                                  : Icons.push_pin_outlined,
                              size: 16)),
                      IconButton(
                          tooltip: 'Remove',
                          onPressed: () => stash.remove(item),
                          icon: const Icon(Icons.close, size: 16))
                    ]);
                  }))
    ]);
  }
}
