import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notchnook/features/floating_lyrics/domain/floating_lyrics_state.dart';
import 'package:notchnook/features/floating_lyrics/presentation/floating_lyrics_overlay.dart';
import 'package:notchnook/features/floating_lyrics/state/floating_lyrics_notifier.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('FloatingLyricsState', () {
    test('default constructor sets expected defaults', () {
      const state = FloatingLyricsState();
      expect(state.isVisible, isFalse);
      expect(state.isLocked, isTrue);
      expect(state.isHovered, isFalse);
      expect(state.position, equals(const Offset(100, 100)));
    });

    test('copyWith updates fields correctly', () {
      const state = FloatingLyricsState();
      final updated = state.copyWith(
        isVisible: true,
        isLocked: true,
        isHovered: true,
        position: const Offset(300, 400),
      );

      expect(updated.isVisible, isTrue);
      expect(updated.isLocked, isTrue);
      expect(updated.isHovered, isTrue);
      expect(updated.position, equals(const Offset(300, 400)));
    });

    test('equality and hashCode work as expected', () {
      const state1 = FloatingLyricsState(isVisible: true, isLocked: true);
      const state2 = FloatingLyricsState(isVisible: true, isLocked: true);
      const state3 = FloatingLyricsState(isVisible: false, isLocked: true);

      expect(state1, equals(state2));
      expect(state1.hashCode, equals(state2.hashCode));
      expect(state1, isNot(equals(state3)));
    });
  });

  group('FloatingLyricsNotifier', () {
    test('show and hide toggles visibility', () {
      final notifier = FloatingLyricsNotifier();
      expect(notifier.state.isVisible, isFalse);

      notifier.show(initialPosition: const Offset(200, 500));
      expect(notifier.state.isVisible, isTrue);
      expect(notifier.state.position, equals(const Offset(200, 500)));

      notifier.hide();
      expect(notifier.state.isVisible, isFalse);
      expect(notifier.state.isHovered, isFalse);
    });

    test('toggleLock and setLocked update lock state', () {
      final notifier = FloatingLyricsNotifier();
      expect(notifier.state.isLocked, isTrue);

      notifier.toggleLock();
      expect(notifier.state.isLocked, isFalse);

      notifier.setLocked(true);
      expect(notifier.state.isLocked, isTrue);
    });

    test('updatePosition updates coordinate', () {
      final notifier = FloatingLyricsNotifier();
      notifier.updatePosition(const Offset(450, 650));
      expect(notifier.state.position, equals(const Offset(450, 650)));
    });

    test('setHovered updates hover flag', () {
      final notifier = FloatingLyricsNotifier();
      expect(notifier.state.isHovered, isFalse);

      notifier.setHovered(true);
      expect(notifier.state.isHovered, isTrue);

      notifier.setHovered(false);
      expect(notifier.state.isHovered, isFalse);
    });
  });

  group('FloatingLyricsOverlay Widget', () {
    testWidgets('renders lyrics text without lock/close buttons or toolbars',
        (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              backgroundColor: Colors.transparent,
              body: FloatingLyricsOverlay(),
            ),
          ),
        ),
      );

      // Verify no lock, close, or toolbar buttons exist
      expect(find.byIcon(Icons.close), findsNothing);
      expect(find.byIcon(Icons.lock), findsNothing);
      expect(find.byIcon(Icons.lock_open), findsNothing);
      expect(find.byType(IconButton), findsNothing);
      expect(find.text('No lyrics available'), findsOneWidget);

      final ignorePointer = tester.widget<IgnorePointer>(
        find.descendant(
          of: find.byType(FloatingLyricsOverlay),
          matching: find.byType(IgnorePointer),
        ).first,
      );
      expect(ignorePointer.ignoring, isTrue);
      expect(find.text('DRAG TO REPOSITION'), findsNothing);
    });

    testWidgets('renders positioning controls when unlocked', (tester) async {
      final container = ProviderContainer();
      container.read(floatingLyricsProvider.notifier).setLocked(false);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(
              backgroundColor: Colors.transparent,
              body: FloatingLyricsOverlay(),
            ),
          ),
        ),
      );

      final ignorePointer = tester.widget<IgnorePointer>(
        find.descendant(
          of: find.byType(FloatingLyricsOverlay),
          matching: find.byType(IgnorePointer),
        ).first,
      );
      expect(ignorePointer.ignoring, isFalse);
      expect(find.text('DRAG TO REPOSITION'), findsOneWidget);
      expect(find.text('Click lock icon in notch to lock position'), findsOneWidget);
    });
  });
}
