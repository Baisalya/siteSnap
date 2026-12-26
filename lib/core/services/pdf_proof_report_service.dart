import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:surveycam/core/utils/thumbnail_utils.dart';
import 'pdf_report_approval.dart';

class VisitDetails {
  const VisitDetails(
      {this.compare = false, this.checks = const [], this.client});
  final bool compare;
  final List<({String task, bool done})> checks;
  final PdfReportApproval? client;
  bool get enabled => compare || checks.isNotEmpty || client != null;

  Future<VisitDetails> prepare(List<File> files) async {
    if (compare &&
        (files.length != 2 ||
            files.any((f) => !const ['.jpg', '.jpeg', '.png', '.webp']
                .contains(p.extension(f.path).toLowerCase())))) {
      throw const FormatException(
          'Select two different photos for Before & After.');
    }
    if (checks.length > 12 ||
        checks.any((c) =>
            c.task.trim().isEmpty ||
            c.task.length > 80 ||
            c.task.contains('\n'))) {
      throw const FormatException(
          'Check each task. Use up to 12 tasks of 80 characters.');
    }
    if (client != null && client!.signatureImage == null) {
      throw const FormatException('Ask the client to sign first.');
    }
    return VisitDetails(
        compare: compare,
        checks: List.unmodifiable(checks),
        client: client == null
            ? null
            : await compute(preparePdfReportApproval, client!));
  }
}

enum ProofReportTemplate {
  standard,
  compact,
}

typedef ProofVideoThumbnailGenerator = Future<String?> Function(
  String videoPath, {
  required int maxWidth,
  required int quality,
});

class PdfProofReportService {
  const PdfProofReportService({
    ProofVideoThumbnailGenerator? videoThumbnailGenerator,
  }) : _videoThumbnailGenerator = videoThumbnailGenerator;

  final ProofVideoThumbnailGenerator? _videoThumbnailGenerator;

  static const int maxReportItems = 50;
  static const int maxReportTitleCharacters = 100;
  static const int maxProjectNameCharacters = 80;
  static const int maxDescriptionCharacters = 500;

  Future<File> createReport({
    required List<File> files,
    String? reportTitle,
    String? projectName,
    Map<String, String> photoDescriptions = const <String, String>{},
    ProofReportTemplate template = ProofReportTemplate.standard,
    DateTime? generatedAt,
    Directory? outputDirectory,
    VisitDetails visit = const VisitDetails(),
    void Function(String id, int count)? onGenerated,
    PdfReportApproval? approval,
  }) async {
    if (files.length > maxReportItems) {
      throw ArgumentError(
        'A PDF report can contain at most $maxReportItems captures.',
      );
    }
    final uniqueFiles = <String, File>{};
    for (final file in files) {
      if (file.existsSync()) {
        uniqueFiles[p.normalize(file.absolute.path)] = file;
      }
    }
    final existingFiles = uniqueFiles.values.toList(growable: false);
    if (existingFiles.isEmpty) {
      throw ArgumentError('No existing files were provided for PDF export.');
    }

    if (visit.enabled && existingFiles.length != files.length) {
      throw const FormatException(
          'Some captures are missing or duplicated. Review the selection.');
    }
    final details = await visit.prepare(existingFiles);
    final preparedApproval = approval == null
        ? null
        : await compute(preparePdfReportApproval, approval);

    final generated = generatedAt ?? DateTime.now();
    final title = _cleanReportTitle(reportTitle);
    final cleanedProjectName = _cleanProjectName(projectName);
    final entries = <_ProofReportEntry>[];
    for (final file in existingFiles) {
      final isVideo = _isVideoFile(file.path);
      entries.add(
        await _buildEntry(
          file,
          description: _cleanDescription(photoDescriptions[file.path]),
          isVideo: isVideo,
        ),
      );
    }
    final evidenceId = _createEvidenceId(entries);
    final proofId = _createProofId(
      entries,
      generatedAt: generated,
      reportTitle: title,
      projectName: cleanedProjectName,
      template: template,
      evidenceId: evidenceId,
      approval: preparedApproval,
      visit: details,
    );
    final theme = await _loadTheme();
    final document = pw.Document(
      title: title,
      author: 'SurveyCam',
      subject: 'Field capture proof report',
      keywords: 'SurveyCam, proof, GPS, watermark, field report',
      theme: theme,
    );

    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        // Allow bounded continuation of multiline notes in large reports.
        // Capture and description limits remain unchanged.
        maxPages: maxReportItems * 8 + 10,
        header: (context) =>
            context.pageNumber == 1 ? pw.SizedBox() : _runningHeader(title),
        footer: (context) => _footer(context, proofId),
        build: (context) => [
          _header(
            reportTitle: title,
            projectName: cleanedProjectName,
            generatedAt: generated,
            itemCount: entries.length,
            template: template,
          ),
          pw.SizedBox(height: 20),
          if (details.compare) ...[
            _comparison(entries),
            pw.NewPage(),
          ],
          for (var index = 0; index < entries.length; index++) ...[
            if (index > 0)
              if (template == ProofReportTemplate.standard || index.isEven)
                pw.NewPage()
              else
                pw.NewPage(freeSpace: 260),
            pw.Inseparable(
                child: _captureIntro(
              entries[index],
              number: index + 1,
              compact: template == ProofReportTemplate.compact,
              firstPage: index == 0,
            )),
            // Keep text directly under MultiPage so even a 500-character
            // multiline note can continue on the next page without clipping.
            _entryDescription(entries[index]),
            pw.SizedBox(height: 20),
          ],
          pw.NewPage(),
          if (details.checks.isNotEmpty || details.client != null) ...[
            ..._visitSummary(details),
            pw.NewPage(),
          ],
          ..._verificationAppendix(
              entries, proofId, evidenceId, preparedApproval),
          if (preparedApproval != null) ...[
            pw.NewPage(freeSpace: 292),
            pw.Spacer(),
            _approvalBlock(preparedApproval),
          ],
        ],
      ),
    );

    final directory = outputDirectory ?? await getTemporaryDirectory();
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    final stamp = DateFormat('yyyyMMdd_HHmmss_SSS').format(generated.toLocal());
    final output = File(
      p.join(directory.path,
          'SurveyCam_Proof_${stamp}_${proofId.substring(0, 8)}.pdf'),
    );
    await output.writeAsBytes(await document.save(), flush: true);
    onGenerated?.call(proofId, entries.length);
    return output;
  }

  Future<pw.ThemeData> _loadTheme() async {
    final base = pw.Font.ttf(
      await rootBundle.load('Assets/fonts/NotoSans-Regular.ttf'),
    );
    final bold = pw.Font.ttf(
      await rootBundle.load('Assets/fonts/NotoSans-Bold.ttf'),
    );
    final devanagari = pw.Font.ttf(
      await rootBundle.load('Assets/fonts/NotoSansDevanagari-Regular.ttf'),
    );
    final devanagariBold = pw.Font.ttf(
      await rootBundle.load('Assets/fonts/NotoSansDevanagari-Bold.ttf'),
    );
    final regionalFallbacks = <pw.Font>[];
    for (final fontName in const [
      'NotoSansBengali',
      'NotoSansGujarati',
      'NotoSansGurmukhi',
      'NotoSansKannada',
      'NotoSansMalayalam',
      'NotoSansTamil',
      'NotoSansTelugu',
      'NotoSansArabic',
    ]) {
      regionalFallbacks.add(
        pw.Font.ttf(
          await rootBundle.load('Assets/fonts/$fontName-Regular.ttf'),
        ),
      );
    }

    return pw.ThemeData.withFont(
      base: base,
      bold: bold,
      fontFallback: [devanagari, devanagariBold, ...regionalFallbacks],
    );
  }

  String _cleanReportTitle(String? reportTitle) {
    final cleaned = reportTitle?.trim();
    if (cleaned == null || cleaned.isEmpty) {
      return 'SurveyCam Proof Report';
    }
    return _truncate(cleaned, maxReportTitleCharacters);
  }

  String? _cleanProjectName(String? projectName) {
    final cleaned = projectName?.trim();
    if (cleaned == null || cleaned.isEmpty) return null;
    return _truncate(cleaned, maxProjectNameCharacters);
  }

  String _cleanDescription(String? description) {
    final cleaned = description?.trim() ?? '';
    return _truncate(cleaned, maxDescriptionCharacters);
  }

  String _truncate(String value, int maxCharacters) {
    final runes = value.runes.toList(growable: false);
    if (runes.length <= maxCharacters) return value;
    return '${String.fromCharCodes(runes.take(maxCharacters - 1))}…';
  }

  bool _isVideoFile(String path) {
    final ext = p.extension(path).toLowerCase();
    return ext == '.mp4' || ext == '.mov' || ext == '.avi' || ext == '.mkv';
  }

  Future<_ProofReportEntry> _buildEntry(
    File file, {
    required String description,
    required bool isVideo,
  }) async {
    final stat = await file.stat();
    final sha = await _sha256(file);
    return _ProofReportEntry(
      fileName: p.basename(file.path),
      sizeBytes: stat.size,
      modifiedAt: stat.modified,
      sha256: sha,
      description: description,
      previewBytes: await _previewBytes(file, isVideo: isVideo),
      isVideo: isVideo,
    );
  }

  Future<Uint8List?> _previewBytes(File file, {required bool isVideo}) async {
    try {
      Uint8List bytes;
      if (isVideo) {
        // Use high resolution for PDF reports
        final generator = _videoThumbnailGenerator;
        final thumbPath = generator == null
            ? await ThumbnailUtils.generateVideoThumbnail(
                file.path,
                maxWidth: 1280,
                quality: 90,
              )
            : await generator(
                file.path,
                maxWidth: 1280,
                quality: 90,
              );
        if (thumbPath == null) return null;
        bytes = await File(thumbPath).readAsBytes();
      } else {
        bytes = await file.readAsBytes();
      }

      return await compute(_compressProofPreview, bytes);
    } catch (_) {
      return null;
    }
  }

  Future<String> _sha256(File file) async {
    final digest = await sha256.bind(file.openRead()).first;
    return digest.toString();
  }

  String _createEvidenceId(List<_ProofReportEntry> entries) {
    final evidence = entries
        .map((entry) => '${entry.sha256}:${entry.sizeBytes}')
        .toList()
      ..sort();
    return sha256
        .convert(utf8.encode(jsonEncode(evidence)))
        .toString()
        .substring(0, 24);
  }

  String _createProofId(
    List<_ProofReportEntry> entries, {
    required DateTime generatedAt,
    required String reportTitle,
    required String? projectName,
    required ProofReportTemplate template,
    required VisitDetails visit,
    required String evidenceId,
    PdfReportApproval? approval,
  }) {
    final seed = jsonEncode({
      'version': visit.enabled ? 4 : (approval == null ? 2 : 3),
      if (visit.enabled)
        'visit': {
          'compare': visit.compare,
          'tasks': [
            for (final c in visit.checks) [c.task, c.done]
          ],
          if (visit.client != null)
            'client': [
              visit.client!.signerName,
              sha256.convert(visit.client!.signatureImage!).toString()
            ]
        },
      'generatedAt': generatedAt.toUtc().toIso8601String(),
      'reportTitle': reportTitle,
      'projectName': projectName,
      'template': template.name,
      'evidenceId': evidenceId,
      if (approval != null)
        'authorisation': {
          'companyName': approval.companyName,
          'signerName': approval.signerName,
          'signerRole': approval.signerRole,
          'stampSha256': approval.stampImage == null
              ? null
              : sha256.convert(approval.stampImage!).toString(),
          'signatureSha256': approval.signatureImage == null
              ? null
              : sha256.convert(approval.signatureImage!).toString(),
        },
      'files': entries
          .map((entry) => {
                'name': entry.fileName,
                'size': entry.sizeBytes,
                'sha256': entry.sha256,
                'modifiedAt': entry.modifiedAt.toUtc().toIso8601String(),
                'description': entry.description,
                'isVideo': entry.isVideo,
              })
          .toList(),
    });
    return sha256.convert(utf8.encode(seed)).toString().substring(0, 24);
  }

  pw.Widget _header({
    required String reportTitle,
    required String? projectName,
    required DateTime generatedAt,
    required int itemCount,
    required ProofReportTemplate template,
  }) {
    final generatedText =
        DateFormat('dd MMM yyyy, hh:mm a').format(generatedAt.toLocal());
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text('SURVEYCAM',
                style: pw.TextStyle(
                  color: PdfColors.blue700,
                  fontSize: 9,
                  fontWeight: pw.FontWeight.bold,
                  letterSpacing: 1.8,
                )),
            pw.Text('FIELD PROOF REPORT',
                style: const pw.TextStyle(
                    color: PdfColors.grey600, fontSize: 8, letterSpacing: 1)),
          ],
        ),
        pw.SizedBox(height: 12),
        pw.Text(reportTitle,
            style: pw.TextStyle(
              color: PdfColors.blueGrey900,
              fontSize: 22,
              fontWeight: pw.FontWeight.bold,
              lineSpacing: 2,
            )),
        pw.SizedBox(height: 6),
        pw.Text(
            projectName?.isNotEmpty == true
                ? 'Project: $projectName'
                : 'Project: All captures',
            style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700)),
        pw.SizedBox(height: 14),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(child: _summaryValue('GENERATED', generatedText)),
            pw.Expanded(
                child: _summaryValue('CAPTURES', '$itemCount selected')),
            _summaryValue(
                'LAYOUT',
                template == ProofReportTemplate.standard
                    ? 'Standard'
                    : 'Compact'),
          ],
        ),
        pw.SizedBox(height: 12),
        pw.Container(height: 2, color: PdfColors.blue700),
      ],
    );
  }

  pw.Widget _summaryValue(String label, String value) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(label,
            style: const pw.TextStyle(
                fontSize: 7, color: PdfColors.grey600, letterSpacing: .6)),
        pw.SizedBox(height: 4),
        pw.Text(value,
            style:
                const pw.TextStyle(fontSize: 9, color: PdfColors.blueGrey900)),
      ],
    );
  }

  pw.Widget _runningHeader(String title) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 14),
      padding: const pw.EdgeInsets.only(bottom: 8),
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300)),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
              child: pw.Text(title,
                  maxLines: 2,
                  style: const pw.TextStyle(
                      fontSize: 9, color: PdfColors.grey700))),
          pw.SizedBox(width: 20),
          pw.Text('SURVEYCAM',
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.blue700)),
        ],
      ),
    );
  }

  pw.Widget _captureIntro(
    _ProofReportEntry entry, {
    required int number,
    required bool compact,
    required bool firstPage,
  }) {
    final pageWidth = PdfPageFormat.a4.width - 72;
    final modified =
        DateFormat('dd MMM yyyy, hh:mm a').format(entry.modifiedAt.toLocal());
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            _captureLabel(number),
            if (entry.isVideo)
              _videoBadge()
            else
              pw.Text('PHOTO',
                  style: const pw.TextStyle(
                      fontSize: 8,
                      color: PdfColors.grey600,
                      letterSpacing: .8)),
          ],
        ),
        pw.SizedBox(height: 10),
        if (compact)
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              _previewBox(entry, width: 190, maxHeight: 142),
              pw.SizedBox(width: 16),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(entry.fileName,
                        style: pw.TextStyle(
                            fontSize: 10,
                            color: PdfColors.blueGrey900,
                            fontWeight: pw.FontWeight.bold)),
                    pw.SizedBox(height: 12),
                    _summaryValue('FILE MODIFIED', modified),
                    pw.SizedBox(height: 10),
                    _summaryValue('FILE SIZE', _formatBytes(entry.sizeBytes)),
                  ],
                ),
              ),
            ],
          )
        else ...[
          pw.Text(entry.fileName,
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
          pw.SizedBox(height: 8),
          _previewBox(entry,
              width: pageWidth, maxHeight: firstPage ? 330 : 430),
          pw.SizedBox(height: 10),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('File modified: $modified',
                  style: const pw.TextStyle(
                      fontSize: 8, color: PdfColors.grey600)),
              pw.Text(_formatBytes(entry.sizeBytes),
                  style: const pw.TextStyle(
                      fontSize: 8, color: PdfColors.grey600)),
            ],
          ),
        ],
        pw.SizedBox(height: 12),
        pw.Text('FIELD DESCRIPTION',
            style: pw.TextStyle(
                fontSize: 8,
                color: PdfColors.blueGrey900,
                fontWeight: pw.FontWeight.bold,
                letterSpacing: .6)),
        pw.SizedBox(height: 6),
      ],
    );
  }

  pw.Widget _captureLabel(int number) {
    return pw.Text('Capture ${number.toString().padLeft(2, '0')}',
        style: pw.TextStyle(
            fontSize: 12,
            color: PdfColors.blueGrey900,
            fontWeight: pw.FontWeight.bold));
  }

  pw.Widget _comparison(List<_ProofReportEntry> entries) {
    return pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      for (var i = 0; i < 2; i++) ...[
        if (i == 1) pw.SizedBox(width: 12),
        pw.Expanded(
            child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
              pw.Text(i == 0 ? '01   BEFORE' : '02   AFTER',
                  style: pw.TextStyle(
                      color: i == 0 ? PdfColors.blueGrey700 : PdfColors.teal700,
                      fontWeight: pw.FontWeight.bold,
                      fontSize: 13)),
              pw.SizedBox(height: 8),
              _previewBox(entries[i], width: 250, maxHeight: 305),
              pw.SizedBox(height: 8),
              pw.Text(
                  'File modified: ${DateFormat('dd MMM yyyy, HH:mm').format(entries[i].modifiedAt.toLocal())}',
                  style: const pw.TextStyle(fontSize: 9)),
            ])),
      ]
    ]);
  }

  List<pw.Widget> _visitSummary(VisitDetails visit) => [
        if (visit.checks.isNotEmpty) ...[
          pw.Text('Site checklist',
              style:
                  pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 19)),
          pw.SizedBox(height: 8),
          pw.Text(
              '${visit.checks.where((c) => c.done).length} of ${visit.checks.length} completed'),
          pw.SizedBox(height: 12),
          for (final c in visit.checks)
            pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 5),
                child: pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.SizedBox(
                          width: 66,
                          child: pw.Text(c.done ? 'DONE' : 'PENDING',
                              style: pw.TextStyle(
                                  fontSize: 10,
                                  color: c.done
                                      ? PdfColors.teal700
                                      : PdfColors.orange900))),
                      pw.Expanded(
                          child: pw.Text(c.task,
                              style: const pw.TextStyle(fontSize: 11)))
                    ])),
        ],
        if (visit.client case final client?) ...[
          pw.NewPage(freeSpace: 200),
          pw.SizedBox(height: 18),
          pw.Text('Client sign-off',
              style:
                  pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 16)),
          pw.SizedBox(height: 8),
          pw.Image(pw.MemoryImage(client.signatureImage!),
              width: 210, height: 76, fit: pw.BoxFit.contain),
          pw.Text(client.signerName),
        ],
      ];

  pw.Widget _entryDescription(_ProofReportEntry entry) {
    return pw.Text(
      entry.description.isEmpty
          ? 'No description provided.'
          : entry.description,
      overflow: pw.TextOverflow.span,
      style: pw.TextStyle(
        fontSize: 10,
        lineSpacing: 3,
        color:
            entry.description.isEmpty ? PdfColors.grey600 : PdfColors.grey800,
      ),
    );
  }

  pw.Widget _previewBox(
    _ProofReportEntry entry, {
    required double width,
    required double maxHeight,
  }) {
    final preview = entry.previewBytes;
    if (preview == null) {
      return pw.Container(
        width: width,
        height: maxHeight > 220 ? 220 : maxHeight,
        alignment: pw.Alignment.center,
        decoration: pw.BoxDecoration(
          color: PdfColors.grey100,
          border: pw.Border.all(color: PdfColors.grey300),
        ),
        child: pw.Text('Preview unavailable',
            style: const pw.TextStyle(color: PdfColors.grey700, fontSize: 10)),
      );
    }
    final image = pw.MemoryImage(preview);
    final naturalHeight = width * (image.height ?? 1) / (image.width ?? 1);
    final height = naturalHeight.clamp(64.0, maxHeight).toDouble();
    final playSize = height > 200 ? 38.0 : 26.0;
    return pw.Container(
      width: width,
      height: height,
      alignment: pw.Alignment.center,
      decoration: pw.BoxDecoration(
        color: PdfColors.grey50,
        border: pw.Border.all(color: PdfColors.grey200, width: .5),
      ),
      child: pw.Stack(
        alignment: pw.Alignment.center,
        children: [
          pw.Image(image, width: width, height: height, fit: pw.BoxFit.contain),
          if (entry.isVideo)
            pw.Container(
              width: playSize,
              height: playSize,
              decoration: const pw.BoxDecoration(
                color: PdfColors.white,
                shape: pw.BoxShape.circle,
              ),
              child: pw.Center(
                child: pw.SizedBox(
                  width: playSize * .35,
                  height: playSize * .4,
                  child: pw.Polygon(
                    points: [
                      PdfPoint(0, 0),
                      PdfPoint(playSize * .35, playSize * .2),
                      PdfPoint(0, playSize * .4),
                    ],
                    fillColor: PdfColors.blueGrey900,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  pw.Widget _videoBadge() {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: pw.BoxDecoration(
        color: PdfColors.blueGrey800,
        borderRadius: pw.BorderRadius.circular(3),
      ),
      child: pw.Text('VIDEO PREVIEW',
          style: pw.TextStyle(
              color: PdfColors.white,
              fontSize: 7,
              fontWeight: pw.FontWeight.bold)),
    );
  }

  List<pw.Widget> _verificationAppendix(
    List<_ProofReportEntry> entries,
    String proofId,
    String evidenceId,
    PdfReportApproval? approval,
  ) {
    return [
      pw.Text('Verification appendix',
          style: pw.TextStyle(
              fontSize: 20,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.blueGrey900)),
      pw.SizedBox(height: 10),
      pw.Text(
        'Review the previews with their visible watermark details. '
        'Use the original file records and SHA-256 hashes below to compare '
        'the exported evidence with the saved media files. '
        'Video items are represented by still previews.',
        style: const pw.TextStyle(
            fontSize: 9, lineSpacing: 2, color: PdfColors.grey700),
      ),
      pw.SizedBox(height: 14),
      pw.Table(columnWidths: const {
        0: pw.FixedColumnWidth(100),
        1: pw.FlexColumnWidth(),
      }, children: [
        _detailRow('Report proof ID', proofId.toUpperCase()),
        _detailRow('Evidence set ID', evidenceId.toUpperCase()),
        if (approval?.stampImage != null)
          _detailRow('Stamp SHA-256',
              sha256.convert(approval!.stampImage!).toString()),
        if (approval?.signatureImage != null)
          _detailRow('Signature SHA-256',
              sha256.convert(approval!.signatureImage!).toString()),
      ]),
      pw.SizedBox(height: 16),
      for (var index = 0; index < entries.length; index++)
        pw.Container(
          margin: const pw.EdgeInsets.only(bottom: 12),
          padding: const pw.EdgeInsets.all(12),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.grey300, width: .6),
            borderRadius: pw.BorderRadius.circular(4),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              _captureLabel(index + 1),
              pw.SizedBox(height: 8),
              _entryDetails(entries[index]),
            ],
          ),
        ),
    ];
  }

  pw.Widget _approvalBlock(PdfReportApproval approval) {
    pw.Widget markColumn({required bool stamp}) {
      final bytes = stamp ? approval.stampImage : approval.signatureImage;
      if (bytes == null) return pw.SizedBox();
      return pw
          .Column(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
        pw.SizedBox(
            height: 94,
            child: pw.Center(
                child: pw.Image(pw.MemoryImage(bytes),
                    width: stamp ? 130 : 180,
                    height: 90,
                    fit: pw.BoxFit.contain))),
        pw.SizedBox(height: 6),
        pw.Text(stamp ? approval.companyName : approval.signerName,
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(
                fontSize: 10,
                color: PdfColors.blueGrey900,
                fontWeight: pw.FontWeight.bold)),
        if (!stamp && approval.signerRole.isNotEmpty) ...[
          pw.SizedBox(height: 3),
          pw.Text(approval.signerRole,
              textAlign: pw.TextAlign.center,
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
        ],
        pw.SizedBox(height: 5),
        pw.Text(stamp ? 'Company stamp' : 'Authorised signatory',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
      ]);
    }

    return pw.SizedBox(
        height: 280,
        child: pw.Container(
          padding: const pw.EdgeInsets.only(top: 12),
          decoration: const pw.BoxDecoration(
              border: pw.Border(
                  top: pw.BorderSide(color: PdfColors.grey400, width: .6))),
          child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('Authorised by',
                    style: pw.TextStyle(
                        fontSize: 12,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.blueGrey900)),
                if (approval.stampImage == null &&
                    approval.companyName.isNotEmpty) ...[
                  pw.SizedBox(height: 4),
                  pw.Text(approval.companyName,
                      style: const pw.TextStyle(
                          fontSize: 9, color: PdfColors.grey700)),
                ],
                pw.SizedBox(height: 8),
                pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Expanded(child: markColumn(stamp: true)),
                      pw.SizedBox(width: 24),
                      pw.Expanded(child: markColumn(stamp: false)),
                    ]),
                pw.Spacer(),
                pw.Text(
                    'Company-provided stamp/signature images. No certificate-based digital signature.',
                    style: const pw.TextStyle(
                        fontSize: 7, color: PdfColors.grey600)),
              ]),
        ));
  }

  pw.Widget _entryDetails(_ProofReportEntry entry) {
    final modified =
        DateFormat('dd MMM yyyy, hh:mm a').format(entry.modifiedAt.toLocal());
    return pw.Table(
      columnWidths: const {
        0: pw.FixedColumnWidth(90),
        1: pw.FlexColumnWidth(),
      },
      children: [
        _detailRow('Original file', entry.fileName),
        _detailRow('Media type', entry.isVideo ? 'Video' : 'Photo'),
        _detailRow('File modified', modified),
        _detailRow('File size', _formatBytes(entry.sizeBytes)),
        _detailRow('SHA-256', entry.sha256),
      ],
    );
  }

  pw.TableRow _detailRow(String label, String value) {
    return pw.TableRow(children: [
      pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 5, right: 10),
        child: pw.Text(label,
            style: pw.TextStyle(
                fontSize: 8,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.grey700)),
      ),
      pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 5),
        child: pw.Text(value,
            style:
                const pw.TextStyle(fontSize: 8, color: PdfColors.blueGrey900)),
      ),
    ]);
  }

  pw.Widget _footer(pw.Context context, String proofId) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 12),
      padding: const pw.EdgeInsets.only(top: 8),
      decoration: const pw.BoxDecoration(
        border:
            pw.Border(top: pw.BorderSide(color: PdfColors.grey300, width: .5)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text('Report ${proofId.substring(0, 8).toUpperCase()}',
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
          pw.Text('Page ${context.pageNumber} of ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
        ],
      ),
    );
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    final kb = bytes / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
    return '${(kb / 1024).toStringAsFixed(1)} MB';
  }
}

Uint8List? _compressProofPreview(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;

  const maxDimension = 1100;
  final longestSide =
      decoded.width > decoded.height ? decoded.width : decoded.height;
  final resized = longestSide <= maxDimension
      ? decoded
      : decoded.width >= decoded.height
          ? img.copyResize(decoded, width: maxDimension)
          : img.copyResize(decoded, height: maxDimension);
  return Uint8List.fromList(img.encodeJpg(resized, quality: 78));
}

class _ProofReportEntry {
  const _ProofReportEntry({
    required this.fileName,
    required this.sizeBytes,
    required this.modifiedAt,
    required this.sha256,
    required this.description,
    required this.previewBytes,
    required this.isVideo,
  });

  final String fileName;
  final int sizeBytes;
  final DateTime modifiedAt;
  final String sha256;
  final String description;
  final Uint8List? previewBytes;
  final bool isVideo;

  String get shortHash => sha256.substring(0, 16);
}
