import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notchnook/features/notch/presentation/faded_marquee_text.dart';

void main() {
  group('FadedMarqueeText Widget Tests', () {
    testWidgets('renders short text statically without overflow', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 300,
                child: FadedMarqueeText(
                  text: 'Short lyrics',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.text('Short lyrics'), findsOneWidget);
      // Short text fitting within 300px should not have a ShaderMask
      expect(find.byType(ShaderMask), findsNothing);
    });

    testWidgets('renders long text with ShaderMask and initiates scrolling', (tester) async {
      const longSentence =
          'This is a very long lyric sentence that definitely overflows the narrow notch space and needs marquee scrolling';

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 100,
                child: FadedMarqueeText(
                  text: longSentence,
                  style: TextStyle(fontSize: 12),
                  pauseDuration: Duration(milliseconds: 100),
                ),
              ),
            ),
          ),
        ),
      );

      // Trigger frame post-callback
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text(longSentence), findsOneWidget);
      expect(find.byType(ShaderMask), findsOneWidget);

      // Advance through pause duration to verify forward animation triggers without crashing
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pump(const Duration(milliseconds: 500));
    });

    testWidgets('resets animation when text changes to a new lyric line', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 100,
                child: FadedMarqueeText(
                  text: 'First very long lyric line that definitely overflows the container bounds',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // Update widget with new text
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 100,
                child: FadedMarqueeText(
                  text: 'Second lyric line',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Second lyric line'), findsOneWidget);
    });
  });
}
