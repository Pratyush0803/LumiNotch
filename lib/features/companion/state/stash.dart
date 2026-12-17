import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../../../core/window/window_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef Item = ({String text, Uint8List? image, bool pinned, DateTime saved});

Uint8List bitmapPreview(Uint8List dib) {
  final bmp = Uint8List(dib.length + 14);
  final header = ByteData.sublistView(bmp);
  header.setUint16(0, 0x4d42, Endian.little);
  header.setUint32(2, bmp.length, Endian.little);
  header.setUint32(10, 54, Endian.little);
  bmp.setRange(14, bmp.length, dib);
  return bmp;
}

/// Session-only references. Removal never touches the filesystem or OS clipboard.
class Stash extends StateNotifier<List<Item>> {
  Stash(this.limit) : super(const []);
  int limit;

  void resize(int capacity) {
    if (limit == capacity) return;
    limit = capacity;
    if (state.length > capacity) {
      _set([
        for (final (i, item) in state.indexed)
          if (i < capacity || item.pinned) item
      ]);
    }
  }

  Timer? _expiry;
  Duration? _lifetime;

  Future<String> capture({bool Function()? allowed}) async {
    try {
      final data = Platform.isWindows
          ? await WindowService.readClip()
          : (await Clipboard.getData(Clipboard.kTextPlain))?.text;
      if (!mounted || allowed?.call() == false) return '';
      if (data is Uint8List && data.length > 40) {
        final header = ByteData.sublistView(data);
        final label =
            'Image · ${header.getInt32(4, Endian.little)} × ${header.getInt32(8, Endian.little).abs()}';
        return add(label, image: data) ? 'Saved' : 'Clip limit reached';
      }
      if (data is String && data.trim().isNotEmpty) {
        return add(data) ? 'Saved' : 'Clip limit reached';
      }
      return 'No eligible clip';
    } catch (_) {
      return 'Clipboard unavailable';
    }
  }

  bool add(String text, {Uint8List? image}) {
    if (text.trim().isEmpty || text.length > 65536) return false;
    final old = state
        .where((e) => e.text == text && listEquals(e.image, image))
        .firstOrNull;
    final rest = state.where((e) => e != old).toList();
    if (old == null && rest.length >= limit) {
      final i = rest.lastIndexWhere((e) => !e.pinned);
      if (i < 0) return false;
      rest.removeAt(i);
    }
    if (image != null) {
      var bytes =
          rest.fold<int>(image.length, (n, e) => n + (e.image?.length ?? 0));
      while (bytes > 24 * 1024 * 1024) {
        final i = rest.lastIndexWhere((e) => !e.pinned && e.image != null);
        if (i < 0) return false;
        bytes -= rest.removeAt(i).image!.length;
      }
    }
    _set([
      (
        text: text,
        image: image,
        pinned: old?.pinned ?? false,
        saved: DateTime.now()
      ),
      ...rest
    ]);
    return true;
  }

  void remove(Item item) => _set(state.where((e) => e != item).toList());
  void clear() => _set(state.where((e) => e.pinned).toList());
  void pin(Item item) => _set([
        for (final e in state)
          e == item
              ? (
                  text: e.text,
                  image: e.image,
                  pinned: !e.pinned,
                  saved: e.saved
                )
              : e
      ]);
  void expireAfter(Duration? lifetime) {
    if (_lifetime == lifetime) return;
    _lifetime = lifetime;
    if (state.isEmpty) return;
    _set(state);
  }

  void _set(List<Item> items) {
    _expiry?.cancel();
    final life = _lifetime;
    final now = DateTime.now();
    final kept = <Item>[];
    Duration? next;
    for (final e in items) {
      if (life != null && !e.pinned) {
        final left = e.saved.add(life).difference(now);
        if (left <= Duration.zero) continue;
        if (next == null || left < next) next = left;
      }
      kept.add(e);
    }
    state = [...kept.where((e) => e.pinned), ...kept.where((e) => !e.pinned)];
    if (next != null) _expiry = Timer(next, () => _set(state));
  }

  @override
  void dispose() {
    _expiry?.cancel();
    super.dispose();
  }
}

// Consent is deliberately session-only. Pending reads are invalidated on stop.
class ClipMonitor extends StateNotifier<bool> {
  ClipMonitor(this.stash) : super(false);
  final Stash stash;
  bool _busy = false;
  Future<bool> setEnabled(bool enabled) async {
    if (_busy || state == enabled) return state;
    _busy = true;
    try {
      if (!enabled) {
        WindowService.instance.onClipboardChange = null;
        state = false;
      }
      final active = await WindowService.monitor(enabled);
      if (!mounted) {
        if (active) await WindowService.monitor(false);
        return false;
      }
      if (enabled && active) {
        state = true;
        WindowService.instance.onClipboardChange = () {
          if (mounted && state) stash.capture(allowed: () => mounted && state);
        };
      }
    } catch (_) {
      if (mounted) state = false;
    } finally {
      _busy = false;
    }
    return mounted && state;
  }

  @override
  void dispose() {
    if (state) {
      WindowService.instance.onClipboardChange = null;
      unawaited(WindowService.monitor(false).catchError((_) => false));
    }
    super.dispose();
  }
}

final monitorProvider = StateNotifierProvider<ClipMonitor, bool>(
    (ref) => ClipMonitor(ref.read(clipsProvider.notifier)));

final shelfProvider =
    StateNotifierProvider<Stash, List<Item>>((ref) => Stash(50));
final clipsProvider =
    StateNotifierProvider<Stash, List<Item>>((ref) => Stash(20));
