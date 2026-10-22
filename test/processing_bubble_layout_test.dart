import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:surveycam/features/camera/presentation/processing_bubble_layout.dart';

void main() {
  test('initial zero-size frame never produces reversed clamp bounds', () {
    final offset = defaultProcessingBubbleOffset(Size.zero);
    expect(offset, Offset.zero);
    for (final expanded in [false, true]) {
      expect(clampProcessingBubbleOffset(offset, Size.zero, expanded),
          Offset.zero);
    }
  });

  test('a window smaller than the bubble anchors it at the origin', () {
    for (final expanded in [false, true]) {
      expect(
        clampProcessingBubbleOffset(
            const Offset(200, 400), const Size(40, 80), expanded),
        Offset.zero,
      );
    }
  });

  test('normal camera layout preserves its position and margins', () {
    const screen = Size(390, 844);
    final offset = defaultProcessingBubbleOffset(screen);
    expect(offset.dx, 312);
    expect(offset.dy, closeTo(354.48, 0.001));
    expect(clampProcessingBubbleOffset(offset, screen, false), offset);
    expect(clampProcessingBubbleOffset(const Offset(-5, -5), screen, true),
        const Offset(8, 76));
    expect(clampProcessingBubbleOffset(const Offset(999, 999), screen, true),
        const Offset(110, 654));
  });

  test('small nonzero window uses the available space without throwing', () {
    const screen = Size(100, 150);
    expect(defaultProcessingBubbleOffset(screen), const Offset(22, 0));
    expect(clampProcessingBubbleOffset(const Offset(200, 400), screen, false),
        const Offset(26, 66));
  });
}
