import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:surveycam/features/overlay/domain/saved_note.dart';
import 'package:surveycam/features/overlay/presentation/saved_notes_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<SavedNotesController> controller() async {
    final result = SavedNotesController();
    addTearDown(result.dispose);
    await result.ready;
    return result;
  }

  test('history preserves all lines of an extra note across reloads', () async {
    final notes = await controller();
    await notes.addNote('Foundation checked\nPhoto taken\nApproved');
    await notes.markAsUsed(notes.state.single);
    final reloaded = await controller();
    expect(reloaded.state.single.text,
        'Foundation checked\nPhoto taken\nApproved');
  });

  test('reuse preserves the note ID and favourite without duplicates',
      () async {
    final notes = await controller();
    await notes.addNote('Inspection complete');
    final id = notes.state.single.id;
    await notes.toggleFavorite(id);
    await notes.addNote('Another note');
    await notes.addNote('  Inspection complete  ');
    expect(notes.state, hasLength(2));
    expect(notes.state.first.id, id);
    expect(notes.state.first.isFavorite, isTrue);
    final reloaded = await controller();
    expect(reloaded.state.first.isFavorite, isTrue);
  });

  test('legacy histories retain text and default to non-favourite', () async {
    SharedPreferences.setMockInitialValues({
      'saved_watermark_notes': [
        jsonEncode({'id': 'old', 'text': 'Site A\nChecked', 'lastUsedAt': 12}),
      ],
    });
    final notes = await controller();
    expect(notes.state.single.text, 'Site A\nChecked');
    expect(notes.state.single.isFavorite, isFalse);
  });

  test('deduping stored histories retains an older favourite', () async {
    SharedPreferences.setMockInitialValues({
      'saved_watermark_notes': [
        jsonEncode(SavedNote(
                id: 'older', text: 'Note', lastUsedAt: 1, isFavorite: true)
            .toJson()),
        jsonEncode(
            SavedNote(id: 'newer', text: 'Note', lastUsedAt: 2).toJson()),
      ],
    });
    final notes = await controller();
    expect(notes.state.single.id, 'newer');
    expect(notes.state.single.isFavorite, isTrue);
  });

  test('rapid favourite and delete actions persist in order', () async {
    final notes = await controller();
    await notes.addNote('First');
    final first = notes.state.single;
    await notes.addNote('Second');
    await Future.wait([
      notes.toggleFavorite(first.id),
      notes.deleteNote(first.id),
      notes.addNote('Third'),
    ]);
    // A stale row must not resurrect a deleted note or its favourite state.
    await notes.markAsUsed(first);
    final reloaded = await controller();
    expect(reloaded.state.map((note) => note.text), ['Third', 'Second']);
  });

  test('actions before initial load preserve existing history', () async {
    SharedPreferences.setMockInitialValues({
      'saved_watermark_notes': [
        jsonEncode(
            SavedNote(id: 'old', text: 'Existing', lastUsedAt: 1).toJson()),
      ],
    });
    final notes = SavedNotesController();
    addTearDown(notes.dispose);
    await notes.addNote('New');
    expect(notes.state.map((note) => note.text), ['New', 'Existing']);
  });

  test('history keeps older notes available for a future Pro unlock', () async {
    final notes = await controller();
    for (var index = 0; index < 12; index++) {
      await notes.addNote('Note $index');
    }
    expect((await controller()).state, hasLength(12));
  });
}
