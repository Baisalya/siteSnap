import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:surveycam/core/monetization/premium_access_gate.dart';
import 'package:surveycam/core/monetization/premium_feature.dart';
import 'package:surveycam/core/monetization/premium_policy.dart';
import 'package:surveycam/core/monetization/rewarded_feature_access.dart';
import 'package:surveycam/features/overlay/domain/saved_note.dart';
import 'package:surveycam/features/overlay/presentation/saved_notes_provider.dart';

/// The basic history is always available; advanced tools share one Pro gate.
class NoteHistorySection extends ConsumerStatefulWidget {
  const NoteHistorySection({
    super.key,
    required this.noteController,
    required this.onSelected,
  });

  final TextEditingController noteController;
  final ValueChanged<SavedNote> onSelected;

  @override
  ConsumerState<NoteHistorySection> createState() => _NoteHistorySectionState();
}

class _NoteHistorySectionState extends ConsumerState<NoteHistorySection> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  bool _favoritesOnly = false;
  bool _sessionAccess = false;
  bool _unlocking = false;

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _unlock() async {
    if (_unlocking) return;
    setState(() => _unlocking = true);
    try {
      final granted = await requestPremiumFeatureAccess(
        context: context,
        ref: ref,
        feature: PremiumFeature.savedTemplates,
      );
      if (!mounted || !granted) return;
      // A rewarded use covers this editor session, including searching and
      // managing favourites. Closing and reopening requires a new unlock.
      final rewarded = ref
          .read(rewardedFeatureAccessProvider)
          .contains(PremiumFeature.savedTemplates);
      if (rewarded) {
        setState(() => _sessionAccess = true);
        consumeRewardedFeature(ref, PremiumFeature.savedTemplates);
      }
    } finally {
      if (mounted) setState(() => _unlocking = false);
    }
  }

  Future<void> _delete(SavedNote note) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete saved note?'),
        content: Text(
          note.text,
          maxLines: 5,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _save(
        () => ref.read(savedNotesProvider.notifier).deleteNote(note.id));
  }

  Future<void> _save(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not save note changes. Please try again.'),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final notes = ref.watch(savedNotesProvider);
    final fullAccess = _sessionAccess ||
        ref.watch(premiumPolicyProvider).canUse(PremiumFeature.savedTemplates);
    final available = fullAccess ? notes : notes.take(7).toList();
    final query = fullAccess ? _search.text.trim().toLowerCase() : '';
    final filtered = available.where((note) {
      return (!fullAccess || !_favoritesOnly || note.isFavorite) &&
          note.text.toLowerCase().contains(query);
    }).toList();

    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 12),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        collapsedShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Colors.white12),
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Colors.white12),
        ),
        iconColor: Colors.white70,
        collapsedIconColor: Colors.white54,
        leading: const Icon(Icons.history_rounded, color: Colors.blueAccent),
        title: const Text('Note history',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
        subtitle: Text(
          fullAccess
              ? '${notes.length} saved • Tap to choose or manage'
              : 'Latest 7 notes • More tools with Pro',
          style: const TextStyle(color: Colors.white54, fontSize: 12),
        ),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                ChoiceChip(
                  label: Text(fullAccess ? 'All history' : 'Recent 7'),
                  labelStyle: const TextStyle(color: Colors.white),
                  backgroundColor: const Color(0xFF252525),
                  selectedColor: Colors.blueAccent.withValues(alpha: .25),
                  checkmarkColor: Colors.blueAccent,
                  selected: !fullAccess || !_favoritesOnly,
                  onSelected: (_) => setState(() => _favoritesOnly = false),
                ),
                ChoiceChip(
                  labelStyle: const TextStyle(color: Colors.white),
                  backgroundColor: const Color(0xFF252525),
                  selectedColor: Colors.blueAccent.withValues(alpha: .25),
                  checkmarkColor: Colors.blueAccent,
                  avatar: Icon(
                    fullAccess ? Icons.star_rounded : Icons.lock_outline,
                    size: 16,
                    color: Colors.amberAccent,
                  ),
                  label: const Text('Favourites'),
                  selected: fullAccess && _favoritesOnly,
                  onSelected: _unlocking
                      ? null
                      : (_) async {
                          if (!fullAccess) {
                            await _unlock();
                            return;
                          }
                          setState(() => _favoritesOnly = true);
                        },
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (fullAccess)
            TextField(
              key: const PageStorageKey('note-history-search'),
              controller: _search,
              style: const TextStyle(color: Colors.white),
              onChanged: (_) {
                setState(() {});
                if (_scroll.hasClients) _scroll.jumpTo(0);
              },
              decoration: InputDecoration(
                hintText: 'Search notes',
                hintStyle: const TextStyle(color: Colors.white54),
                prefixIcon: const Icon(Icons.search, color: Colors.white54),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.close, color: Colors.white54),
                        onPressed: () => setState(_search.clear),
                      ),
                isDense: true,
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            )
          else
            InkWell(
              onTap: _unlocking ? null : _unlock,
              borderRadius: BorderRadius.circular(12),
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Row(children: [
                  Icon(Icons.search, color: Colors.white54),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text('Search notes with Pro',
                        style: TextStyle(color: Colors.white70)),
                  ),
                  Icon(Icons.lock_outline, color: Colors.white54, size: 18),
                ]),
              ),
            ),
          const SizedBox(height: 8),
          if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Text(
                query.isNotEmpty
                    ? 'No matching notes. Try another search.'
                    : fullAccess && _favoritesOnly
                        ? 'No favourites yet. Tap the star beside a note.'
                        : 'No notes yet. Apply an extra note to save it here.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white54, fontSize: 13),
              ),
            )
          else
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height < 500 ? 160 : 280,
              ),
              child: Scrollbar(
                controller: _scroll,
                thumbVisibility: true,
                child: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: widget.noteController,
                  builder: (context, value, _) => ListView.builder(
                    key: const PageStorageKey('note-history-scroll'),
                    controller: _scroll,
                    primary: false,
                    shrinkWrap: true,
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final note = filtered[index];
                      final selected = note.text == value.text.trim();
                      return ListTile(
                        key: ValueKey(note.id),
                        contentPadding:
                            const EdgeInsets.only(left: 8, right: 4),
                        selected: selected,
                        selectedTileColor:
                            Colors.blueAccent.withValues(alpha: .12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                        title: Text(
                          note.text,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 14),
                        ),
                        subtitle: selected
                            ? const Text('Selected • Apply to use',
                                style: TextStyle(
                                    color: Colors.blueAccent, fontSize: 11))
                            : null,
                        onTap: () {
                          FocusScope.of(context).unfocus();
                          widget.onSelected(note);
                        },
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (fullAccess)
                              IconButton(
                                tooltip: note.isFavorite
                                    ? 'Remove from favourites'
                                    : 'Add to favourites',
                                icon: Icon(
                                  note.isFavorite
                                      ? Icons.star_rounded
                                      : Icons.star_border_rounded,
                                  color: note.isFavorite
                                      ? Colors.amberAccent
                                      : Colors.white54,
                                ),
                                onPressed: () => _save(() => ref
                                    .read(savedNotesProvider.notifier)
                                    .toggleFavorite(note.id)),
                              ),
                            IconButton(
                              tooltip: 'Delete note',
                              icon: const Icon(Icons.delete_outline_rounded,
                                  color: Colors.white54, size: 21),
                              onPressed: () => _delete(note),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          if (!fullAccess) ...[
            const Divider(color: Colors.white12),
            const Text(
              'Keep your latest 7 notes free. Get full history, search and favourites with monthly or yearly Pro.',
              style:
                  TextStyle(color: Colors.white70, fontSize: 12, height: 1.4),
            ),
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: _unlocking ? null : _unlock,
              icon: const Icon(Icons.workspace_premium_outlined, size: 18),
              label: Text(_unlocking ? 'Opening…' : 'Unlock more tools'),
            ),
            const Text(
              'Rewarded access, where available, unlocks one editing session.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white54, fontSize: 11),
            ),
          ],
        ],
      ),
    );
  }
}
