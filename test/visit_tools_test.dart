import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image/image.dart' as img;
import 'package:surveycam/core/monetization/premium_policy.dart';
import 'package:surveycam/core/monetization/team_work.dart';
import 'package:surveycam/core/services/pdf_report_approval.dart';
import 'package:surveycam/core/services/pdf_proof_report_service.dart';
import 'package:surveycam/features/gallery/presentation/visit_editor.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Studio and Business include report tools, Pro alone does not', () {
    expect(const PremiumPolicy().canUseVisitTools, false);
    expect(
        const PremiumPolicy(userHasProPurchase: true).canUseVisitTools, false);
    expect(const PremiumPolicy(userHasStudioPurchase: true).canUseVisitTools,
        true);
    expect(const PremiumPolicy(hasBusiness: true).canUseVisitTools, true);
  });
  test(
      'Site warning distinguishes outside, uncertain, stale, and invalid fixes',
      () {
    final now = DateTime.utc(2026, 12, 21);
    Position fix(double lat, {int age = 0}) => Position(
        latitude: lat,
        longitude: 0,
        accuracy: 5,
        altitude: 0,
        heading: 0,
        altitudeAccuracy: 1,
        headingAccuracy: 1,
        speed: 0,
        speedAccuracy: 1,
        timestamp: now.subtract(Duration(seconds: age)));
    expect(readSite('not json'), isNull);
    expect(readSite('{"lat":92,"lng":0,"radius":100}'), isNull);
    final site = readSite('{"lat":0,"lng":0,"radius":100}')!;
    expect(siteWarning(site, fix(0), now), isNull);
    expect(siteWarning(site, fix(0.0015), now), contains('outside'));
    expect(siteWarning(site, fix(0.0009), now), contains('uncertain'));
    expect(siteWarning(site, fix(0, age: 300), now), contains('No recent'));
    expect(siteWarning(site, null, now), contains('No recent'));
  });
  testWidgets(
      'Checklist tracks pending tasks and sign-off validates the client name',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final draft = VisitDraft();
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: VisitEditor(draft: draft, files: [File('a.mp4')])))));
    await tester.tap(find.text('Studio report tools'));
    await tester.pumpAndSettle();
    expect(find.text('Select exactly two photos in Gallery'), findsOneWidget);
    await tester.tap(find.text('Site checklist'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    final ctx = tester.element(find.byType(VisitEditor));
    final details = await draft.finish(ctx);
    expect(details!.checks.first.done, true);
    expect(details.checks.last.done, false);
    draft.sign = true;
    await expectLater(draft.finish(ctx), throwsFormatException);
    expect(tester.takeException(), isNull);
  });
  test(
      'Two-photo comparison supports client and company signatures and binds checklist to proof ID',
      () async {
    final tmp = await Directory.systemTemp.createTemp('visit_pdf_');
    addTearDown(() => tmp.delete(recursive: true));
    final image = img.Image(width: 200, height: 120);
    img.fill(image, color: img.ColorRgb8(230, 170, 80));
    final before =
        await File('${tmp.path}/before.jpg').writeAsBytes(img.encodeJpg(image));
    img.fill(image, color: img.ColorRgb8(33, 105, 95));
    final after =
        await File('${tmp.path}/after.jpg').writeAsBytes(img.encodeJpg(image));
    final ink = img.encodePng(image);
    final ids = <String>[];
    Future<File> render(bool done, {bool reverse = false}) =>
        const PdfProofReportService().createReport(
            files: reverse ? [after, before] : [before, after],
            generatedAt: DateTime.utc(2026, 1, 2),
            approval:
                PdfReportApproval(signerName: 'Site lead', signatureImage: ink),
            visit: VisitDetails(
                compare: true,
                checks: [(task: 'Check outlet', done: done)],
                client: PdfReportApproval(
                    signerName: 'Client', signatureImage: ink)),
            onGenerated: (id, count) {
              expect(count, 2);
              ids.add(id);
            },
            outputDirectory: tmp);
    final pdf = await render(false);
    expect(String.fromCharCodes(await pdf.openRead(0, 4).first), '%PDF');
    await render(true);
    await render(true, reverse: true);
    expect(ids.toSet().length, 3);
    await expectLater(
        const PdfProofReportService().createReport(
            files: [before, before],
            visit: const VisitDetails(compare: true),
            outputDirectory: tmp),
        throwsFormatException);
    await expectLater(
        const VisitDetails(compare: true).prepare([before, File('a.mp4')]),
        throwsFormatException);
  });
}
