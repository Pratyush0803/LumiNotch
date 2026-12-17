import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:screen_retriever/screen_retriever.dart';
import 'package:notchnook/core/window/display_layout.dart';
import 'package:notchnook/core/window/window_service.dart';
import 'package:notchnook/features/companion/state/agenda.dart';
import 'package:notchnook/features/companion/state/stash.dart';
import 'package:notchnook/features/companion/presentation/agenda_panel.dart';

void main() {
  test('negative monitor origin scales with destination DPI', () {
    const monitor = Display(
        id: '2',
        size: Size(1280, 720),
        visiblePosition: Offset(-1280, -100),
        scaleFactor: 1.5);
    expect(displayBounds(monitor, const Size(520, 220), 1),
        const Rect.fromLTWH(-1350, -150, 780, 330));
    expect(displayBounds(monitor, null, 1.5),
        const Rect.fromLTWH(-1280, -100, 1280, 719));
  });
  test('calendar import skips ambiguous zones, cancellation and recurrence',
      () {
    const source =
        'BEGIN:VEVENT\r\nDTSTART:20300102T121500Z\r\nSUMMARY:Tea\r\n m sync\r\nEND:VEVENT';
    final parsed = readCalendar(source +
        source.replaceAll('DTSTART:', 'DTSTART;TZID=Asia/Kolkata:') +
        source.replaceAll('SUMMARY:', 'STATUS:CANCELLED\nSUMMARY:') +
        source.replaceAll('SUMMARY:', 'RRULE:FREQ=DAILY\nSUMMARY:'));
    expect(parsed.single.at.toUtc(), DateTime.utc(2030, 1, 2, 12, 15));
    expect(parsed.single.title, 'Team sync');
  });
  testWidgets('agenda accepts local reminders and dismisses them',
      (tester) async {
    await tester.pumpWidget(const ProviderScope(
        child: MaterialApp(
            home: Scaffold(
                body:
                    SizedBox(width: 488, height: 156, child: AgendaPanel())))));
    await tester.tap(find.byTooltip('Next day'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), '15:30 Team sync');
    await tester.tap(find.byTooltip('Add reminder'));
    await tester.pump();
    expect(find.text('Team sync'), findsOneWidget);
    await tester.tap(find.byTooltip('Dismiss reminder'));
    await tester.pump();
    expect(find.text('Team sync'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('history listens only after consent and stops on disable',
      (tester) async {
    final scope = ProviderContainer();
    addTearDown(scope.dispose);
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('notchnook/overlay'), (call) async {
      calls.add(call.method);
      return call.arguments;
    });
    expect(scope.read(monitorProvider), false);
    expect(calls, isEmpty);
    final control = scope.read(monitorProvider.notifier);
    expect(await control.setEnabled(true), true);
    WindowService.instance.onClipboardChange!();
    await tester.pump();
    expect(await control.setEnabled(false), false);
    expect(WindowService.instance.onClipboardChange, isNull);
    expect(calls, ['watchClipboard', 'readClip', 'watchClipboard']);
  }, skip: !Platform.isWindows);
}
