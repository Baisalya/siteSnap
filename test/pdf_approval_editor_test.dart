import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:surveycam/core/services/company_stamp_storage.dart';
import 'package:surveycam/features/gallery/presentation/pdf_approval_editor.dart';
import 'package:surveycam/features/gallery/presentation/pdf_signature_pad.dart';

import 'core/services/pdf_approval_fixtures.dart';

class _MemoryStamps extends CompanyStampStorage {
  final values = <SavedCompanyStamp>[];
  final images = <String, Uint8List>{};
  @override
  Future<List<SavedCompanyStamp>> load() async => List.of(values);
  @override
  Future<SavedCompanyStamp> save(String companyName, Uint8List bytes) async {
    final stamp = SavedCompanyStamp(
        id: 'saved',
        companyName: companyName,
        path: '${Directory.systemTemp.path}/missing-stamp-test.png',
        contentHash: 'hash');
    values
      ..clear()
      ..add(stamp);
    images[stamp.id] = bytes;
    return stamp;
  }

  @override
  Future<Uint8List> read(String id) async => images[id]!;
  @override
  Future<void> delete(String id) async {
    values.removeWhere((stamp) => stamp.id == id);
  }
}

void main() {
  Future<PdfApprovalDraft> mount(WidgetTester tester,
      {bool marks = true}) async {
    await tester.binding.setSurfaceSize(const Size(360, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final draft = PdfApprovalDraft(storage: _MemoryStamps());
    addTearDown(draft.dispose);
    draft.company.text = 'Site Works';
    draft.name.text = 'Sample Signatory';
    draft.role.text = 'Engineer';
    if (marks) {
      await tester.runAsync(() => draft.setImage(sampleStamp(), isStamp: true));
      await tester
          .runAsync(() => draft.setImage(sampleSignature(), isStamp: false));
    }
    await tester.pumpWidget(MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
            body: SafeArea(
                child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: PdfApprovalEditor(draft: draft))))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Company stamp & signature'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Include authorisation'));
    await tester.pumpAndSettle();
    return draft;
  }

  testWidgets('mode choices exclude other marks and show the approval preview',
      (tester) async {
    final draft = await mount(tester);
    expect(draft.buildApproval()!.signatureImage, isNull);
    await tester.tap(find.text('Both'));
    await tester.pumpAndSettle();
    expect(draft.buildApproval()!.signatureImage, isNotNull);
    expect(draft.buildApproval()!.stampImage, isNotNull);
    await tester.ensureVisible(find.text('Authorisation preview'));
    await tester.pumpAndSettle();
    expect(find.text('Authorisation preview'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Signature only'));
    await tester.tap(find.text('Signature only'));
    await tester.pumpAndSettle();
    expect(draft.buildApproval()!.stampImage, isNull);
    expect(find.text('Upload stamp'), findsNothing);
    expect(find.text('Draw signature'), findsOneWidget);
  });

  testWidgets('stamp can be removed without clearing the signature',
      (tester) async {
    final draft = await mount(tester);
    await tester.ensureVisible(find.text('Remove stamp'));
    await tester.tap(find.text('Remove stamp'));
    await tester.pumpAndSettle();
    expect(draft.stamp, isNull);
    expect(draft.signature, isNotNull);
    expect(draft.buildApproval, throwsFormatException);
  });

  testWidgets(
      'saved stamps can be chosen again and deletion asks for confirmation',
      (tester) async {
    final draft = await mount(tester);
    await draft.saveStamp();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Saved stamps (1)'));
    await tester.tap(find.text('Saved stamps (1)'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete saved stamp'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(draft.savedStamps, hasLength(1));
    await tester.tap(find.byTooltip('Delete saved stamp'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(draft.savedStamps, isEmpty);
    expect(find.textContaining('No saved stamps yet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'approval editor stays scrollable at large text on a narrow phone',
      (tester) async {
    await mount(tester);
    await tester.binding.setSurfaceSize(const Size(320, 568));
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.tap(find.text('Both'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Draw signature'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('signature pad rejects a blank signature and supports clear',
      (tester) async {
    await tester
        .pumpWidget(const MaterialApp(home: Scaffold(body: PdfSignaturePad())));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'Use signature'))
            .onPressed,
        isNull);
    final area = find.byKey(const Key('signature-drawing-area'));
    final origin = tester.getTopLeft(area);
    final gesture = await tester.startGesture(origin + const Offset(40, 45));
    await gesture.moveBy(const Offset(80, 30));
    await gesture.moveBy(const Offset(80, -20));
    await gesture.up();
    await tester.pump();
    expect(
        tester
            .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'Use signature'))
            .onPressed,
        isNotNull);
    await tester.tap(find.text('Clear'));
    await tester.pump();
    expect(
        tester
            .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'Use signature'))
            .onPressed,
        isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('drawn signature exports a transparent PNG', (tester) async {
    final result = Completer<Uint8List?>();
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
      builder: (context) => TextButton(
          onPressed: () async {
            result.complete(await showPdfSignaturePad(context));
          },
          child: const Text('Sign')),
    ))));
    await tester.tap(find.text('Sign'));
    await tester.pumpAndSettle();
    final origin =
        tester.getTopLeft(find.byKey(const Key('signature-drawing-area')));
    final gesture = await tester.startGesture(origin + const Offset(40, 45));
    await gesture.moveBy(const Offset(60, 30));
    await gesture.moveBy(const Offset(80, -20));
    await gesture.up();
    await tester.pump();
    await tester.tap(find.text('Use signature'));
    // Native PNG encoding and the route Future complete in separate zones.
    // Allow I/O and pump UI microtasks until both have finished.
    for (var attempt = 0; attempt < 200 && !result.isCompleted; attempt++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump();
    }
    expect(result.isCompleted, isTrue);
    final bytes = await result.future;
    await tester.pumpAndSettle();
    final image = img.decodePng(bytes!)!;
    expect(image.getPixel(0, 0).a, 0);
    expect(image.any((pixel) => pixel.a > 0), isTrue);
    expect(tester.takeException(), isNull);
  });
}
