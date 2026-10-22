import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:surveycam/core/services/pdf_proof_report_service.dart';

int pageCount(File file) {
  final source = latin1.decode(file.readAsBytesSync());
  return RegExp(r'/Type\s*/Page(?:\s|/|>)').allMatches(source).length;
}

Future<File> samplePhoto(
  Directory folder,
  String name, {
  int width = 640,
  int height = 400,
}) async {
  final image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(199, 220, 233));
  img.fillRect(image,
      x1: 0,
      y1: height ~/ 2,
      x2: width - 1,
      y2: height - 1,
      color: img.ColorRgb8(154, 161, 148));
  for (var index = 0; index < 4; index++) {
    final left = 20 + index * width ~/ 4;
    img.fillRect(image,
        x1: left,
        y1: height ~/ 4,
        x2: left + width ~/ 5,
        y2: height * 3 ~/ 4,
        color: img.ColorRgb8(210, 197, 174));
    img.fillRect(image,
        x1: left + 9,
        y1: height ~/ 3,
        x2: left + width ~/ 7,
        y2: height ~/ 2,
        color: img.ColorRgb8(86, 109, 120));
  }
  img.fillRect(image,
      x1: 0,
      y1: height - 96,
      x2: width - 1,
      y2: height - 1,
      color: img.ColorRgb8(24, 39, 55));
  for (final line in ['SURVEYCAM SAMPLE', 'Site A | 15 Oct 2026']) {
    img.drawString(image, line,
        font: img.arial24,
        x: 16,
        y: line.startsWith('SURVEYCAM') ? height - 80 : height - 44,
        color: img.ColorRgb8(255, 255, 255));
  }
  final file = File('${folder.path}/$name');
  await file.writeAsBytes(img.encodeJpg(image, quality: 85));
  await file.setLastModified(DateTime(2026, 10, 15, 15, 35));
  return file;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('surveycam_pdf_layout_');
  });
  tearDown(() async => directory.delete(recursive: true));

  test('standard and compact paginate mixed captures with an appendix',
      () async {
    final reviewPath = Platform.environment['SURVEYCAM_PDF_REVIEW_DIR'];
    final folder = reviewPath == null ? directory : Directory(reviewPath);
    await folder.create(recursive: true);
    final landscape = await samplePhoto(folder, 'north-elevation.jpg');
    final portrait = await samplePhoto(folder, 'entrance-inspection.jpg',
        width: 400, height: 640);
    final thumbnail = await samplePhoto(folder, 'walkthrough-preview.jpg');
    final video = File('${folder.path}/site-walkthrough.mp4');
    await video.writeAsString('Sample video fixture - preview injected');
    await video.setLastModified(DateTime(2026, 10, 15, 15, 40));
    final files = [landscape, portrait, video];
    final descriptions = {
      landscape.path: 'North elevation: surface finish inspected. '
          'Window frames are aligned and the work area is clear. '
          'Minor touch-up at the lower corner is scheduled before handover.',
      portrait.path:
          'Entrance inspection: door frame and access route checked. '
              'The threshold is level. Finish the remaining sealant work, then '
              'record the final inspection for client handover.',
      video.path: 'Walkthrough records the approach, main entrance and north '
          'elevation. Review the original video alongside these still previews.',
    };
    final service = PdfProofReportService(
        videoThumbnailGenerator:
            (_, {required maxWidth, required quality}) async => thumbnail.path);
    for (final template in ProofReportTemplate.values) {
      final report = await service.createReport(
        files: files,
        reportTitle: 'Site inspection report',
        projectName: 'Sector 21 - Site A',
        photoDescriptions: descriptions,
        template: template,
        generatedAt: DateTime(2026, 10, 15, 16, 10),
        outputDirectory: folder,
      );
      expect(
          pageCount(report), template == ProofReportTemplate.standard ? 4 : 3);
      if (reviewPath != null) {
        await report.copy('${folder.path}/${template.name}-report.pdf');
      }
    }
    if (reviewPath != null) {
      await File('${folder.path}/expected.json').writeAsString(jsonEncode({
        'descriptions': descriptions.values.toList(),
        'files': [
          for (final file in files)
            {
              'name': file.uri.pathSegments.last,
              'sha256': sha256.convert(await file.readAsBytes()).toString(),
            }
        ],
      }));
    }
  });

  for (final template in ProofReportTemplate.values) {
    test('${template.name} continues a full multiline description across pages',
        () async {
      final file = await samplePhoto(directory, 'capture.jpg');
      final description =
          List.generate(100, (index) => 'L${index.toString().padLeft(3, '0')}')
              .join('\n');
      expect(description.length, 499);
      final report = await const PdfProofReportService().createReport(
        files: [file],
        template: template,
        photoDescriptions: {file.path: description},
        outputDirectory: directory,
      );
      expect(pageCount(report), greaterThan(2));
      final reviewPath = Platform.environment['SURVEYCAM_PDF_REVIEW_DIR'];
      if (reviewPath != null) {
        await report.copy('$reviewPath/${template.name}-long-note.pdf');
      }
    });
  }

  test('all 50 accepted captures are exported beyond twenty pages', () async {
    final source =
        await samplePhoto(directory, 'source.jpg', width: 80, height: 60);
    final files = <File>[];
    for (var index = 0; index < PdfProofReportService.maxReportItems; index++) {
      files.add(await source.copy('${directory.path}/capture-$index.jpg'));
    }
    final report = await const PdfProofReportService().createReport(
      files: files,
      outputDirectory: directory,
    );
    expect(pageCount(report), greaterThanOrEqualTo(51));
  });

  test('unavailable photo and video previews retain their file records',
      () async {
    final photo = File('${directory.path}/unreadable.jpg');
    final video = File('${directory.path}/unavailable.mp4');
    await photo.writeAsString('No decodable image');
    await video.writeAsString('No decodable video');
    final report = await PdfProofReportService(
        videoThumbnailGenerator: (_,
                {required maxWidth, required quality}) async =>
            null).createReport(
      files: [photo, video],
      template: ProofReportTemplate.compact,
      outputDirectory: directory,
    );
    expect(pageCount(report), 2);
  });
}
