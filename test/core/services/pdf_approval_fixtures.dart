import 'dart:typed_data';
import 'package:image/image.dart' as img;

Uint8List sampleStamp({bool alternate = false}) {
  final image = img.Image(width: 360, height: 360, numChannels: 4);
  img.fill(image, color: img.ColorRgba8(255, 255, 255, 255));
  final ink =
      alternate ? img.ColorRgb8(155, 38, 56) : img.ColorRgb8(26, 74, 139);
  for (var radius = 146; radius <= 150; radius++) {
    img.drawCircle(image, x: 180, y: 180, radius: radius, color: ink);
  }
  for (var radius = 132; radius <= 134; radius++) {
    img.drawCircle(image, x: 180, y: 180, radius: radius, color: ink);
  }
  img.drawString(image, 'SAMPLE',
      font: img.arial24, x: 133, y: 115, color: ink);
  img.drawString(image, 'SITE WORKS',
      font: img.arial24, x: 103, y: 166, color: ink);
  img.drawString(image, 'STAMP', font: img.arial24, x: 140, y: 217, color: ink);
  return Uint8List.fromList(img.encodePng(image));
}

Uint8List sampleSignature() {
  final image = img.Image(width: 480, height: 180, numChannels: 4);
  img.fill(image, color: img.ColorRgba8(255, 255, 255, 255));
  final points = [
    [25, 105],
    [63, 35],
    [46, 137],
    [108, 66],
    [91, 118],
    [141, 76],
    [159, 107],
    [190, 84],
    [211, 102],
    [242, 79],
    [276, 100],
    [344, 64],
  ];
  for (var index = 1; index < points.length; index++) {
    img.drawLine(image,
        x1: points[index - 1][0],
        y1: points[index - 1][1],
        x2: points[index][0],
        y2: points[index][1],
        thickness: 4,
        color: img.ColorRgb8(21, 50, 92));
  }
  img.drawLine(image,
      x1: 60,
      y1: 143,
      x2: 406,
      y2: 119,
      thickness: 3,
      color: img.ColorRgb8(21, 50, 92));
  return Uint8List.fromList(img.encodePng(image));
}
