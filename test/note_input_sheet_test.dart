import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:surveycam/core/monetization/premium_policy.dart';
import 'package:surveycam/features/camera/presentation/camera_settings_provider.dart';
import 'package:surveycam/features/camera/presentation/note_input_sheet.dart';
import 'package:surveycam/features/overlay/domain/saved_note.dart';
import 'package:surveycam/features/overlay/presentation/overlay_preview_state.dart';
import 'package:surveycam/features/overlay/presentation/overlay_settings_provider.dart';
import 'package:surveycam/features/overlay/presentation/saved_notes_provider.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({
        'auto_fetch_location': false,
        'saved_watermark_notes': [
          jsonEncode(SavedNote(
            id: 'saved',
            text: 'Inspection complete\nReady for handover',
            lastUsedAt: 1,
          ).toJson())
        ],
      }));

  Future<ProviderContainer> openSheet(
    WidgetTester tester, {
    Size size = const Size(360, 720),
    double keyboard = 0,
    String initial = '\nOriginal note',
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = ProviderContainer(overrides: [
      premiumPolicyProvider
          .overrideWithValue(const PremiumPolicy(freeLaunchMode: false)),
    ]);
    addTearDown(container.dispose);
    await container.read(cameraSettingsProvider.notifier).ready;
    await container.read(overlaySettingsProvider.notifier).ready;
    await container.read(savedNotesProvider.notifier).ready;
    container.read(overlayPreviewProvider.notifier).state =
        container.read(overlayPreviewProvider).copyWith(note: initial);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(viewInsets: EdgeInsets.only(bottom: keyboard)),
          child: child!,
        ),
        home: Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                      child: const Text('Edit'),
                      onPressed: () => showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        builder: (_) => const NoteInputSheet(),
                      ),
                    ))),
      ),
    ));
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('selecting history preserves multiline draft until Apply',
      (tester) async {
    final container = await openSheet(tester);
    await tester.ensureVisible(find.text('Note history'));
    await tester.tap(find.text('Note history'));
    await tester.pumpAndSettle();
    await tester
        .ensureVisible(find.text('Inspection complete\nReady for handover'));
    await tester.tap(find.text('Inspection complete\nReady for handover'));
    await tester.pumpAndSettle();
    expect(container.read(overlayPreviewProvider).note, '\nOriginal note');
    final input = tester.widgetList<TextField>(find.byType(TextField)).last;
    expect(input.controller!.text, 'Inspection complete\nReady for handover');
    await tester.tap(find.text('Apply Configuration'));
    await tester.pumpAndSettle();
    expect(container.read(overlayPreviewProvider).note,
        '\nInspection complete\nReady for handover');
    expect(container.read(savedNotesProvider), hasLength(1));
    expect(container.read(savedNotesProvider).single.text,
        'Inspection complete\nReady for handover');
  });

  testWidgets('closing after choosing history leaves the applied note intact',
      (tester) async {
    final container = await openSheet(tester);
    await tester.ensureVisible(find.text('Note history'));
    await tester.tap(find.text('Note history'));
    await tester.pumpAndSettle();
    await tester
        .ensureVisible(find.text('Inspection complete\nReady for handover'));
    await tester.tap(find.text('Inspection complete\nReady for handover'));
    await tester.tap(find.widgetWithIcon(IconButton, Icons.close));
    await tester.pumpAndSettle();
    expect(container.read(overlayPreviewProvider).note, '\nOriginal note');
  });

  testWidgets('free users save new history and can apply an empty note',
      (tester) async {
    final container = await openSheet(tester);
    final input = find.byType(TextField).last;
    await tester.enterText(input, 'New free note');
    await tester.tap(find.text('Apply Configuration'));
    await tester.pumpAndSettle();
    expect(container.read(savedNotesProvider).first.text, 'New free note');
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '');
    await tester.tap(find.text('Apply Configuration'));
    await tester.pumpAndSettle();
    expect(container.read(overlayPreviewProvider).note, '');
  });

  testWidgets(
      'landscape keyboard leaves the editor scrollable without overflow',
      (tester) async {
    await openSheet(tester, size: const Size(640, 360), keyboard: 180);
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.text('Apply Configuration'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Apply Configuration').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
