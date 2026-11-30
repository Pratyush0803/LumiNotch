import 'package:flutter_test/flutter_test.dart';
import 'package:notchnook/core/constants/app_constants.dart';
import 'package:notchnook/features/notch/state/notch_mode.dart';

void main() {
  group('NotchDimensions scale math', () {
    test('100% scale returns exact base dimensions', () {
      final richIdle = NotchDimensions.sizeFor(
        NotchMode.idle,
        scale: 1.0,
        hasClosedContent: true,
      );
      expect(richIdle.width, equals(NotchDimensions.richIdleWidth));
      expect(richIdle.height, equals(NotchDimensions.richIdleHeight));

      final minIdle = NotchDimensions.sizeFor(
        NotchMode.idle,
        scale: 1.0,
        hasClosedContent: false,
      );
      expect(minIdle.width, equals(NotchDimensions.idleWidth));
      expect(minIdle.height, equals(NotchDimensions.idleHeight));

      final singleIdle = NotchDimensions.sizeFor(
        NotchMode.idle,
        scale: 1.0,
        activeSlots: 1,
      );
      expect(singleIdle.width, equals(NotchDimensions.singleSlotIdleWidth));
      expect(singleIdle.height, equals(NotchDimensions.richIdleHeight));

      final zeroSlotIdle = NotchDimensions.sizeFor(
        NotchMode.idle,
        scale: 1.0,
        activeSlots: 0,
      );
      expect(zeroSlotIdle.width, equals(85.0));
      expect(singleIdle.width, equals(NotchDimensions.singleSlotIdleWidth));
      expect(richIdle.width, equals(220.0));

      final compact = NotchDimensions.sizeFor(NotchMode.compact, scale: 1.0);
      expect(compact.width, equals(NotchDimensions.compactWidth));
      expect(compact.height, equals(NotchDimensions.compactHeight));

      final media = NotchDimensions.sizeFor(NotchMode.expandedMedia, scale: 1.0);
      expect(media.width, equals(NotchDimensions.mediaWidth));
      expect(media.height, equals(NotchDimensions.mediaHeight));

      final panel = NotchDimensions.sizeFor(NotchMode.largePanel, scale: 1.0);
      expect(panel.width, equals(NotchDimensions.largeWidth));
      expect(panel.height, equals(NotchDimensions.largeHeight));

      final sliver = NotchDimensions.sizeFor(NotchMode.hidden, scale: 1.0);
      expect(sliver.width, equals(NotchDimensions.sliverWidth));
      expect(sliver.height, equals(NotchDimensions.sliverHeight));

      final hoverPeek = NotchDimensions.sizeFor(NotchMode.hoverPeek, scale: 1.0);
      expect(hoverPeek.width, equals(NotchDimensions.hoverPeekWidth));
      expect(hoverPeek.height, equals(NotchDimensions.hoverPeekHeight));
    });

    test('60% minimum scale computes correct proportional dimensions', () {
      final richIdle = NotchDimensions.sizeFor(
        NotchMode.idle,
        scale: 0.6,
        hasClosedContent: true,
      );
      expect(richIdle.width, closeTo(NotchDimensions.richIdleWidth * 0.6, 0.001));
      expect(richIdle.height, closeTo(NotchDimensions.richIdleHeight * 0.6, 0.001));

      final media = NotchDimensions.sizeFor(NotchMode.expandedMedia, scale: 0.6);
      expect(media.width, closeTo(NotchDimensions.mediaWidth * 0.6, 0.001));
      expect(media.height, closeTo(NotchDimensions.mediaHeight * 0.6, 0.001));
    });

    test('120% maximum scale computes correct proportional dimensions', () {
      final richIdle = NotchDimensions.sizeFor(
        NotchMode.idle,
        scale: 1.2,
        hasClosedContent: true,
      );
      expect(richIdle.width, closeTo(NotchDimensions.richIdleWidth * 1.2, 0.001));
      expect(richIdle.height, closeTo(NotchDimensions.richIdleHeight * 1.2, 0.001));

      final media = NotchDimensions.sizeFor(NotchMode.expandedMedia, scale: 1.2);
      expect(media.width, closeTo(NotchDimensions.mediaWidth * 1.2, 0.001));
      expect(media.height, closeTo(NotchDimensions.mediaHeight * 1.2, 0.001));
    });

    test('scales below minScale or above maxScale are clamped', () {
      final under = NotchDimensions.sizeFor(
        NotchMode.idle,
        scale: 0.2,
        hasClosedContent: true,
      );
      expect(under.width, closeTo(NotchDimensions.richIdleWidth * NotchDimensions.minScale, 0.001));

      final over = NotchDimensions.sizeFor(
        NotchMode.idle,
        scale: 2.5,
        hasClosedContent: true,
      );
      expect(over.width, closeTo(NotchDimensions.richIdleWidth * NotchDimensions.maxScale, 0.001));
    });

    test('radiusFor scales corners smoothly with scale factor', () {
      final r100 = NotchDimensions.radiusFor(
        NotchMode.idle,
        scale: 1.0,
        hasClosedContent: true,
      );
      expect(r100.x, closeTo(NotchDimensions.richIdleRadiusValue, 0.001));

      final r80 = NotchDimensions.radiusFor(
        NotchMode.idle,
        scale: 0.8,
        hasClosedContent: true,
      );
      expect(r80.x, closeTo(NotchDimensions.richIdleRadiusValue * 0.8, 0.001));

      final rMedia = NotchDimensions.radiusFor(
        NotchMode.expandedMedia,
        scale: 1.0,
      );
      expect(rMedia.x, closeTo(NotchDimensions.mediaRadiusValue, 0.001));
    });

    test('topWingRadius scales smoothly and clamps', () {
      final w100 = NotchDimensions.topWingRadius(scale: 1.0);
      expect(w100, closeTo(NotchDimensions.topWingRadiusValue, 0.001));

      final w80 = NotchDimensions.topWingRadius(scale: 0.8);
      expect(w80, closeTo(NotchDimensions.topWingRadiusValue * 0.8, 0.001));

      final wClamp = NotchDimensions.topWingRadius(scale: 0.1);
      expect(wClamp, closeTo(NotchDimensions.topWingRadiusValue * NotchDimensions.minScale, 0.001));
    });
  });
}
