import 'dart:io';
import 'package:flutter/material.dart';
import 'package:notchnook/features/media/data/media_service.dart';
import 'package:notchnook/features/media/state/media_notifier.dart';
import 'package:notchnook/features/notch/presentation/notch_shell.dart';
import 'package:notchnook/features/notch/presentation/closed_notch_view.dart';
import 'package:notchnook/core/window/window_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notchnook/features/companion/state/session.dart';
import 'package:notchnook/features/companion/state/stash.dart';
import 'package:notchnook/features/media/domain/media_state.dart';
import 'package:notchnook/features/media/presentation/media_expanded_view.dart';
import 'package:notchnook/features/settings/presentation/settings_panel.dart';
import 'package:notchnook/features/settings/state/settings_notifier.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Player extends Fake implements MediaService {
  @override
  Stream<Duration> get positionStream => const Stream.empty();
  @override
  Stream<MediaState> get mediaStream => const Stream.empty();
  @override
  Duration get position => const Duration(seconds: 3);
  @override
  MediaState get currentState => MediaState.empty;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() =>
      SharedPreferences.setMockInitialValues({'setting_onlineLookup': false}));
  testWidgets(
      'pause excludes time away and delayed callbacks finish exactly once',
      (tester) async {
    var now = DateTime(2026);
    final container = ProviderContainer(overrides: [
      sessionProvider.overrideWith((ref) => SessionController(now: () => now))
    ]);
    addTearDown(container.dispose);
    final control = container.read(sessionProvider.notifier);
    control.reset(5);
    control.toggle();
    now = now.add(const Duration(seconds: 23));
    control.toggle();
    expect(container.read(sessionProvider).label, '04:37');
    now = now.add(const Duration(hours: 1));
    control.toggle();
    expect(container.read(sessionProvider).label, '04:37');
    now = now.add(const Duration(minutes: 6));
    await tester.pump(const Duration(seconds: 1));
    expect(container.read(sessionProvider).done, true);
    expect(container.read(sessionProvider).running, false);
    control.reset(0);
    control.toggle();
    now = now.add(const Duration(seconds: 65));
    control.toggle();
    expect(container.read(sessionProvider).label, '01:05');
  });

  test('deduplicates, protects pins and expires only unpinned references', () {
    final stash = Stash(2);
    addTearDown(stash.dispose);
    stash.add('one');
    stash.pin(stash.state.first);
    stash.add('two');
    stash.add('three');
    stash.add('one');
    expect(stash.state.map((e) => e.text), ['one', 'three']);
    stash.resize(1);
    expect(stash.add('full'), false);
    stash.resize(2);
    stash.add('temporary');
    stash.expireAfter(Duration.zero);
    expect(stash.state.single.text, 'one');
    stash.clear();
    expect(stash.state.single.pinned, true);
    stash.remove(stash.state.single);
    expect(stash.state, isEmpty);
  });

  Widget frame(Widget child, {Size size = const Size(520, 220)}) =>
      ProviderScope(
          overrides: [mediaServiceProvider.overrideWithValue(_Player())],
          child: MaterialApp(
              theme: ThemeData.dark(),
              home: Scaffold(
                  body: Center(
                      child: SizedBox.fromSize(size: size, child: child)))));
  void noop() {}
  Widget panel() => frame(MediaExpandedView(
      media: MediaState.empty,
      onTogglePlayPause: noop,
      onNext: noop,
      onPrevious: noop,
      onSeek: (_) {},
      onOpenSettings: noop,
      onCollapse: noop,
      onToggleFloatingLyrics: noop));

  testWidgets('notch expands, shows a dropped path and collapses',
      (tester) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
        const MethodChannel('dev.leanflutter.plugins/screen_retriever'),
        (call) async => {
              'id': 'main',
              'size': {'width': 1920.0, 'height': 1080.0}
            });
    messenger.setMockMethodCallHandler(
        const MethodChannel('window_manager'), (call) async => true);
    await tester
        .pumpWidget(frame(const NotchShell(), size: const Size(620, 340)));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ClosedNotchView));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('Focus'), findsOneWidget);
    WindowService.instance.onDrop!([r'C:\folder\report.txt']);
    await tester.pumpAndSettle();
    expect(find.text('report.txt'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byTooltip('Collapse'));
    await tester.pumpAndSettle();
    expect(find.byType(ClosedNotchView), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    expect(WindowService.instance.onDrop, isNull);
  }, skip: !Platform.isWindows);

  testWidgets('seek controls respect track bounds', (tester) async {
    Duration? target;
    await tester.pumpWidget(frame(MediaExpandedView(
        media: const MediaState(
            hasMedia: true, title: 'Song', duration: Duration(seconds: 8)),
        onTogglePlayPause: noop,
        onNext: noop,
        onPrevious: noop,
        onSeek: (d) => target = d,
        onOpenSettings: noop,
        onCollapse: noop,
        onToggleFloatingLyrics: noop)));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back 10 seconds'));
    expect(target, Duration.zero);
    await tester.tap(find.byTooltip('Forward 10 seconds'));
    expect(target, const Duration(seconds: 8));
  });

  testWidgets('empty player opens Focus and tasks survive panel switches',
      (tester) async {
    await tester.pumpWidget(panel());
    await tester.pumpAndSettle();
    await tester.tap(find.text('5m'));
    await tester.pumpAndSettle();
    expect(find.text('05:00'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Write tests');
    await tester.tap(find.byTooltip('Add task'));
    await tester.pumpAndSettle();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(find.textContaining('Start playback'), findsOneWidget);
    await tester.tap(find.text('Focus'));
    await tester.pumpAndSettle();
    expect(find.text('Write tests'), findsOneWidget);
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, true);
  });

  testWidgets('clipboard access requires explicit save and copy',
      (tester) async {
    var reads = 0;
    String? written;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('notchnook/overlay'), (call) async {
      if (call.method == 'readClip') {
        reads++;
        return 'hello';
      }
      return null;
    });
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.getData') {
        reads++;
        return {'text': 'hello'};
      }
      if (call.method == 'Clipboard.setData') {
        written = call.arguments['text'] as String;
      }
      return null;
    });
    await tester.pumpWidget(panel());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clips'));
    await tester.pumpAndSettle();
    expect(reads, 0);
    await tester.tap(find.text('Save clipboard'));
    await tester.pumpAndSettle();
    expect(reads, 1);
    await tester.tap(find.byTooltip('Copy text'));
    await tester.pumpAndSettle();
    expect(written, 'hello');
    await tester.enterText(find.byType(TextField), 'absent');
    await tester.pumpAndSettle();
    expect(find.text('No matches'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('settings fit the overlay and flush preferences before quit',
      (tester) async {
    await tester.pumpWidget(
        frame(SettingsPanel(onClose: noop), size: const Size(538, 438)));
    await tester.pumpAndSettle();
    final scope =
        ProviderScope.containerOf(tester.element(find.byType(SettingsPanel)));
    final notifier = scope.read(settingsProvider.notifier);
    await notifier.updateSettings(scope
        .read(settingsProvider)
        .copyWith(reduceMotion: true, expireShelf: true, showTimer: false));
    await notifier.flush();
    await tester.tap(find.text('Tools'));
    await tester.pumpAndSettle();
    expect(find.text('Timer in closed notch'), findsOneWidget);
    await tester.tap(find.text('Notch'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.text('Lyrics'));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('setting_reduceMotion'), true);
    expect(prefs.getBool('setting_expireShelf'), true);
    expect(prefs.getBool('setting_showTimer'), false);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
        frame(SettingsPanel(onClose: noop), size: const Size(538, 438)));
    await tester.pumpAndSettle();
    final restored =
        ProviderScope.containerOf(tester.element(find.byType(SettingsPanel)))
            .read(settingsProvider);
    expect(restored.reduceMotion, true);
    expect(restored.expireShelf, true);
    expect(restored.showTimer, false);
  });
}
