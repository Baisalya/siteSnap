import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

class PdfSignaturePad extends StatefulWidget {
  const PdfSignaturePad({super.key});

  @override
  State<PdfSignaturePad> createState() => _PdfSignaturePadState();
}

class _PdfSignaturePadState extends State<PdfSignaturePad> {
  final _strokes = <List<Offset>>[];
  bool _saving = false;

  Future<void> _save() async {
    if (_saving || !_strokes.any((stroke) => stroke.length > 1)) return;
    setState(() => _saving = true);
    try {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      _SignaturePainter(_strokes).paint(canvas, const Size(1000, 400));
      final picture = recorder.endRecording();
      final image = await picture.toImage(1000, 400);
      picture.dispose();
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) throw StateError('No signature image');
      if (mounted) Navigator.pop(context, data.buffer.asUint8List());
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Could not prepare the signature. Please try again.'),
          behavior: SnackBarBehavior.floating,
        ));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Draw signature',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text('Sign inside the box. This adds a signature image.',
                style: TextStyle(fontSize: 12)),
            const SizedBox(height: 12),
            AspectRatio(
              aspectRatio: 2.5,
              child: LayoutBuilder(builder: (context, constraints) {
                Offset normalise(Offset point) => Offset(
                      (point.dx / constraints.maxWidth).clamp(0, 1),
                      (point.dy / constraints.maxHeight).clamp(0, 1),
                    );
                return DecoratedBox(
                  decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: Colors.blueGrey),
                      borderRadius: BorderRadius.circular(8)),
                  child: ClipRect(
                    child: GestureDetector(
                      key: const Key('signature-drawing-area'),
                      behavior: HitTestBehavior.opaque,
                      onPanStart: _saving
                          ? null
                          : (details) => setState(() =>
                              _strokes.add([normalise(details.localPosition)])),
                      onPanUpdate: _saving
                          ? null
                          : (details) => setState(() => _strokes.last
                              .add(normalise(details.localPosition))),
                      child: CustomPaint(painter: _SignaturePainter(_strokes)),
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 12),
            Wrap(alignment: WrapAlignment.end, spacing: 8, children: [
              TextButton(
                  onPressed: _saving ? null : () => Navigator.pop(context),
                  child: const Text('Cancel')),
              TextButton(
                  onPressed: _saving || _strokes.isEmpty
                      ? null
                      : () => setState(_strokes.clear),
                  child: const Text('Clear')),
              FilledButton(
                  onPressed:
                      _saving || !_strokes.any((stroke) => stroke.length > 1)
                          ? null
                          : _save,
                  child: Text(_saving ? 'Saving…' : 'Use signature')),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _SignaturePainter extends CustomPainter {
  _SignaturePainter(this.strokes);
  final List<List<Offset>> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF183B65)
      ..strokeWidth = size.width * .004
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    for (final stroke in strokes) {
      if (stroke.isEmpty) continue;
      final path = Path()
        ..moveTo(stroke.first.dx * size.width, stroke.first.dy * size.height);
      for (final point in stroke.skip(1)) {
        path.lineTo(point.dx * size.width, point.dy * size.height);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SignaturePainter oldDelegate) => true;
}

Future<Uint8List?> showPdfSignaturePad(BuildContext context) =>
    showDialog<Uint8List>(
        context: context, builder: (_) => const PdfSignaturePad());
