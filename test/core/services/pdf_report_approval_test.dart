import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:surveycam/core/services/company_stamp_storage.dart';
import 'package:surveycam/core/services/pdf_proof_report_service.dart';
import 'package:surveycam/core/services/pdf_report_approval.dart';
import 'package:surveycam/features/gallery/presentation/pdf_approval_editor.dart';

import 'pdf_approval_fixtures.dart';
import 'pdf_proof_report_layout_test.dart' show pageCount, samplePhoto;

class _DelayedStampStorage extends CompanyStampStorage {
  final readResult = Completer<Uint8List>();
  @override
  Future<Uint8List> read(String id) => readResult.future;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late CompanyStampStorage storage;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    directory = await Directory.systemTemp.createTemp('surveycam_stamp_');
    storage =
        CompanyStampStorage(directory: Directory('${directory.path}/stamps'));
  });
  tearDown(() async => directory.delete(recursive: true));

  test('stamp cleanup removes paper while preserving blue ink and alpha', () {
    final png = prepareApprovalImage(ApprovalImageRequest(sampleStamp()));
    final image = img.decodePng(png)!;
    expect(image.getPixel(0, 0).a, 0);
    expect(image.width, lessThan(360));
    expect(image.any((pixel) => pixel.a > 0 && pixel.b > pixel.r * 2), isTrue);
    final kept = img.decodePng(prepareApprovalImage(
        ApprovalImageRequest(sampleStamp(), removeWhiteBackground: false)))!;
    expect(kept.getPixel(10, 10).a, 255);
  });

  test('invalid, empty and oversized mark images are rejected', () {
    expect(() => prepareApprovalImage(ApprovalImageRequest(Uint8List(3))),
        throwsFormatException);
    final blank = Uint8List.fromList(
        img.encodePng(img.Image(width: 50, height: 50, numChannels: 4)));
    expect(() => prepareApprovalImage(ApprovalImageRequest(blank)),
        throwsFormatException);
    expect(
        () => prepareApprovalImage(ApprovalImageRequest(
            Uint8List(PdfReportApproval.maxImageBytes + 1))),
        throwsFormatException);
  });

  test('normalising a reused stamp keeps its pixels and storage hash stable',
      () {
    final original = img.Image(width: 1800, height: 1800, numChannels: 4);
    img.fillRect(original,
        x1: 40,
        y1: 40,
        x2: 1750,
        y2: 1750,
        color: img.ColorRgba8(20, 60, 150, 180));
    final first = prepareApprovalImage(
        ApprovalImageRequest(Uint8List.fromList(img.encodePng(original))));
    final reused = prepareApprovalImage(
        ApprovalImageRequest(first, removeWhiteBackground: false));
    expect(reused, first);
    expect(img.decodePng(first)!.width, lessThanOrEqualTo(1200));
  });

  test('saved stamps survive reload, dedupe and use app-owned copies',
      () async {
    final original = File('${directory.path}/gallery-original.png');
    final bytes = sampleStamp();
    await original.writeAsBytes(bytes);
    final first = await storage.save('  Site Works  ', bytes);
    final duplicate = await storage.save('site works', bytes);
    expect(duplicate.id, first.id);
    expect(first.path, isNot(original.path));
    final reopened =
        CompanyStampStorage(directory: Directory('${directory.path}/stamps'));
    expect((await reopened.load()).single.companyName, 'Site Works');
    expect(await reopened.read(first.id), isNotEmpty);
    await reopened.delete(first.id);
    expect(await reopened.load(), isEmpty);
    expect(original.readAsBytesSync(), bytes);
    expect(await File(first.path).exists(), isFalse);
  });

  test('damaged and path-traversal library entries do not affect saved stamps',
      () async {
    final saved = await storage.save('Site Works', sampleStamp());
    final prefs = await SharedPreferences.getInstance();
    final entries = prefs.getStringList(CompanyStampStorage.preferenceKey)!;
    await prefs.setStringList(CompanyStampStorage.preferenceKey, [
      'broken',
      jsonEncode(
          {'id': '../gallery-original', 'company': 'Unsafe', 'hash': 'bad'}),
      ...entries,
    ]);
    expect((await storage.load()).single.id, saved.id);
    await storage.delete('../gallery-original');
    expect(await File(saved.path).exists(), isTrue);
  });

  test('stamp-only, signature-only and both include only selected marks',
      () async {
    final draft = PdfApprovalDraft(storage: storage);
    addTearDown(draft.dispose);
    expect(draft.buildApproval(), isNull);
    draft.setEnabled(true);
    expect(draft.buildApproval, throwsFormatException);
    draft.company.text = 'Site Works';
    draft.name.text = 'Sample Signatory';
    await draft.setImage(sampleStamp(), isStamp: true);
    await draft.setImage(sampleSignature(), isStamp: false);
    expect(draft.buildApproval()!.signatureImage, isNull);
    draft.setMode(PdfApprovalMode.signature);
    expect(draft.buildApproval()!.stampImage, isNull);
    draft.setMode(PdfApprovalMode.both);
    expect(draft.buildApproval()!.stampImage, isNotNull);
    expect(draft.buildApproval()!.signatureImage, isNotNull);
    draft.setEnabled(false);
    expect(draft.buildApproval(), isNull);
  });

  test('reusing and deleting a saved stamp clears only that report selection',
      () async {
    final draft = PdfApprovalDraft(storage: storage);
    addTearDown(draft.dispose);
    final saved = await storage.save('Saved company', sampleStamp());
    await draft.chooseStamp(saved);
    expect(draft.company.text, 'Saved company');
    expect(draft.stamp, isNotNull);
    await draft.setImage(sampleSignature(), isStamp: false);
    await draft.deleteStamp(saved.id);
    expect(draft.stamp, isNull);
    expect(draft.signature, isNotNull);
  });

  test(
      'authorisation affects proof identity; evidence and existing reports remain usable',
      () async {
    final photo = await samplePhoto(directory, 'capture.jpg');
    const service = PdfProofReportService();
    final generated = DateTime(2026, 10, 15, 16, 10);
    Future<File> export(PdfReportApproval? approval) => service.createReport(
        files: [photo],
        generatedAt: generated,
        approval: approval,
        outputDirectory: directory);
    final unsigned = await export(null);
    final stamp = prepareApprovalImage(ApprovalImageRequest(sampleStamp()));
    final signature =
        prepareApprovalImage(ApprovalImageRequest(sampleSignature()));
    final stamped = await export(
        PdfReportApproval(companyName: 'Site Works', stampImage: stamp));
    final signed = await export(PdfReportApproval(
        signerName: 'Sample Signatory', signatureImage: signature));
    final both = await export(PdfReportApproval(
        companyName: 'Site Works',
        signerName: 'Sample Signatory',
        signerRole: 'Site engineer',
        stampImage: stamp,
        signatureImage: signature));
    final renamed = await export(
        PdfReportApproval(companyName: 'Other company', stampImage: stamp));
    final changed = await export(PdfReportApproval(
        companyName: 'Site Works',
        stampImage: prepareApprovalImage(
            ApprovalImageRequest(sampleStamp(alternate: true)))));
    expect({
      unsigned.path,
      stamped.path,
      signed.path,
      both.path,
      renamed.path,
      changed.path
    }, hasLength(6));
    expect((await export(null)).path, unsigned.path);
    expect(pageCount(stamped), greaterThanOrEqualTo(2));
    final reviewPath = Platform.environment['SURVEYCAM_STAMP_REVIEW_DIR'];
    if (reviewPath != null) {
      await Directory(reviewPath).create(recursive: true);
      await stamped.copy('$reviewPath/stamp-only.pdf');
      await signed.copy('$reviewPath/signature-only.pdf');
      await both.copy('$reviewPath/stamp-and-signature.pdf');
      await unsigned.copy('$reviewPath/unsigned.pdf');
    }
  });

  test('missing signatory name cannot silently export a signature', () async {
    final photo = await samplePhoto(directory, 'capture.jpg');
    await expectLater(
        const PdfProofReportService().createReport(
            files: [photo],
            approval: PdfReportApproval(signatureImage: sampleSignature()),
            outputDirectory: directory),
        throwsFormatException);
  });

  test('rapid saved-stamp choices cannot mix company names and images',
      () async {
    final delayed = _DelayedStampStorage();
    final draft = PdfApprovalDraft(storage: delayed);
    addTearDown(draft.dispose);
    const first = SavedCompanyStamp(
        id: 'first', companyName: 'First company', path: '', contentHash: '');
    const second = SavedCompanyStamp(
        id: 'second', companyName: 'Second company', path: '', contentHash: '');
    final choosing = draft.chooseStamp(first);
    await draft.chooseStamp(second);
    delayed.readResult.complete(sampleStamp());
    await choosing;
    expect(draft.company.text, 'First company');
    expect(draft.stamp, isNotNull);
    expect(draft.busy, isFalse);
  });

  test('compact approval accommodates the maximum signatory text', () async {
    final photo = await samplePhoto(directory, 'capture.jpg');
    final report = await const PdfProofReportService().createReport(
      files: [photo],
      template: ProofReportTemplate.compact,
      approval: PdfReportApproval(
        companyName: List.filled(80, 'W').join(),
        signerName: List.filled(80, 'W').join(),
        signerRole: List.filled(60, 'W').join(),
        stampImage: prepareApprovalImage(ApprovalImageRequest(sampleStamp())),
        signatureImage:
            prepareApprovalImage(ApprovalImageRequest(sampleSignature())),
      ),
      outputDirectory: directory,
    );
    expect(pageCount(report), greaterThanOrEqualTo(2));
    final reviewPath = Platform.environment['SURVEYCAM_STAMP_REVIEW_DIR'];
    if (reviewPath != null) await report.copy('$reviewPath/max-text.pdf');
  });
}
