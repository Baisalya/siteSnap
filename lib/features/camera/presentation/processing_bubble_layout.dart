import 'dart:math' as math;
import 'dart:ui';

Size processingBubbleSize(bool expanded) =>
    expanded ? const Size(272, 172) : const Size(66, 66);

// The first Flutter frame can have Size.zero, and a resized window may be
// smaller than the bubble. Keep clamp bounds ordered even in those frames.
Offset defaultProcessingBubbleOffset(Size screenSize) {
  final bottom = math.max(0.0, screenSize.height - 170);
  return Offset(
    math.max(0.0, screenSize.width - 78),
    (screenSize.height * 0.42).clamp(math.min(96.0, bottom), bottom),
  );
}

Offset clampProcessingBubbleOffset(
  Offset offset,
  Size screenSize,
  bool expanded,
) {
  final size = processingBubbleSize(expanded);
  final right = math.max(0.0, screenSize.width - size.width - 8);
  final bottom = math.max(0.0, screenSize.height - size.height - 18);
  return Offset(
    offset.dx.clamp(math.min(8.0, right), right),
    offset.dy.clamp(math.min(76.0, bottom), bottom),
  );
}
