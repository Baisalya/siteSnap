import 'package:flutter_riverpod/legacy.dart';
import 'package:uuid/uuid.dart';
import 'package:surveycam/features/overlay/data/note_storage.dart';
import 'package:surveycam/features/overlay/domain/saved_note.dart';

final savedNotesProvider =
    StateNotifierProvider<SavedNotesController, List<SavedNote>>(
  (ref) => SavedNotesController(),
);

class SavedNotesController extends StateNotifier<List<SavedNote>> {
  final _storage = NoteStorage();
  final _uuid = const Uuid();
  late final Future<void> ready;
  Future<void> _pendingSave = Future<void>.value();

  SavedNotesController() : super([]) {
    ready = _load();
  }

  Future<void> _load() async {
    final notes = await _storage.loadNotes();
    if (!mounted) return;
    notes.sort((a, b) => b.lastUsedAt.compareTo(a.lastUsedAt));
    final unique = <String, SavedNote>{};
    for (final note in notes) {
      // Old histories have no location marker. Preserve all their text.
      final text = note.text.trim();
      if (text.isEmpty) continue;
      final existing = unique[text];
      unique[text] = existing == null
          ? note.copyWith(text: text)
          : existing.copyWith(
              isFavorite: existing.isFavorite || note.isFavorite,
            );
    }
    state = unique.values.toList();
  }

  /// Accepts only the extra-note field and preserves every line.
  Future<void> addNote(String text) async {
    await ready;
    if (!mounted) return;
    final normalized = text.trim();
    if (normalized.isEmpty) return;
    final matches = state.where((note) => note.text == normalized);
    final existing = matches.isEmpty ? null : matches.first;
    final now = DateTime.now().millisecondsSinceEpoch;
    final note = existing?.copyWith(lastUsedAt: now) ??
        SavedNote(id: _uuid.v4(), text: normalized, lastUsedAt: now);
    state = [note, ...state.where((item) => item.text != normalized)];
    await _persist();
  }

  Future<void> markAsUsed(SavedNote note) async {
    await ready;
    if (!mounted) return;
    final matches = state.where((item) => item.id == note.id);
    if (matches.isEmpty) return;
    state = [
      matches.first.copyWith(lastUsedAt: DateTime.now().millisecondsSinceEpoch),
      ...state.where((item) => item.id != note.id),
    ];
    await _persist();
  }

  Future<void> toggleFavorite(String id) async {
    await ready;
    if (!mounted) return;
    state = [
      for (final note in state)
        if (note.id == id)
          note.copyWith(isFavorite: !note.isFavorite)
        else
          note,
    ];
    await _persist();
  }

  Future<void> deleteNote(String id) async {
    await ready;
    if (!mounted) return;
    state = state.where((note) => note.id != id).toList();
    await _persist();
  }

  Future<void> _persist() {
    final snapshot = List<SavedNote>.of(state);
    // Serialize rapid favourite/delete actions so disk matches the latest UI.
    final save = _pendingSave.then((_) => _storage.saveNotes(snapshot));
    _pendingSave = save.catchError((Object _) {});
    return save;
  }
}
