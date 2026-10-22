import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:surveycam/core/monetization/monetization_market.dart';
import 'package:surveycam/core/monetization/premium_feature.dart';
import 'package:surveycam/core/monetization/premium_policy.dart';
import 'package:surveycam/core/monetization/rewarded_ad_service.dart';
import 'package:surveycam/core/monetization/rewarded_feature_access.dart';
import 'package:surveycam/features/camera/presentation/note_history_section.dart';
import 'package:surveycam/features/overlay/domain/saved_note.dart';
import 'package:surveycam/features/overlay/presentation/saved_notes_provider.dart';

class _EarnedAds extends RewardedAdService {
  int calls = 0;

  @override
  Future<RewardedAdOutcome> show() async {
    calls++;
    return RewardedAdOutcome.earned;
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'saved_watermark_notes': [
        for (var index = 0; index < 10; index++)
          jsonEncode(SavedNote(
            id: 'note-$index',
            text: 'Note $index',
            lastUsedAt: 100 - index,
            isFavorite: index == 8,
          ).toJson()),
      ],
    });
  });

  Future<ProviderContainer> mount(
    WidgetTester tester, {
    bool pro = false,
    bool freeLaunch = false,
    _EarnedAds? ads,
    ValueChanged<SavedNote>? onSelected,
  }) async {
    await tester.binding.setSurfaceSize(const Size(360, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = ProviderContainer(overrides: [
      premiumPolicyProvider.overrideWith((ref) => PremiumPolicy(
            freeLaunchMode: freeLaunch,
            userHasProPurchase: pro,
            rewardedFeatures: ref.watch(rewardedFeatureAccessProvider),
          )),
      monetizationMarketProvider
          .overrideWith((ref) async => MonetizationMarket.india),
      if (ads != null) rewardedAdServiceProvider.overrideWithValue(ads),
    ]);
    addTearDown(container.dispose);
    await container.read(savedNotesProvider.notifier).ready;
    final input = TextEditingController();
    addTearDown(input.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: Scaffold(
          backgroundColor: const Color(0xFF1A1A1A),
          body: SafeArea(
            child: SingleChildScrollView(
              child: NoteHistorySection(
                noteController: input,
                onSelected: (note) {
                  input.text = note.text;
                  onSelected?.call(note);
                },
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(ListView), findsNothing);
    await tester.tap(find.text('Note history'));
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets(
      'free history exposes only seven notes with locked advanced tools',
      (tester) async {
    await mount(tester);
    final list = tester.widget<ListView>(find.byType(ListView));
    expect(list.childrenDelegate.estimatedChildCount, 7);
    expect(find.byType(TextField), findsNothing);
    expect(find.byTooltip('Add to favourites'), findsNothing);
    expect(find.text('Search notes with Pro'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Pro can search old notes, select them and filter favourites',
      (tester) async {
    SavedNote? selected;
    await mount(tester, pro: true, onSelected: (note) => selected = note);
    await tester.enterText(find.byType(TextField), 'NOTE 8');
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<ListView>(find.byType(ListView))
            .childrenDelegate
            .estimatedChildCount,
        1);
    await tester.tap(find.text('Note 8'));
    await tester.pumpAndSettle();
    expect(selected?.id, 'note-8');
    expect(find.text('Selected • Apply to use'), findsOneWidget);
    await tester.tap(find.byTooltip('Clear search'));
    await tester.tap(find.text('Favourites'));
    await tester.pumpAndSettle();
    expect(find.text('Note 8'), findsOneWidget);
    await tester.tap(find.byTooltip('Remove from favourites'));
    await tester.pumpAndSettle();
    expect(find.text('No favourites yet. Tap the star beside a note.'),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('delete asks for confirmation and persists only after confirming',
      (tester) async {
    final container = await mount(tester);
    await tester.tap(find.byTooltip('Delete note').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(container.read(savedNotesProvider), hasLength(10));
    await tester.tap(find.byTooltip('Delete note').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(container.read(savedNotesProvider), hasLength(9));
    final reloaded = SavedNotesController();
    await reloaded.ready;
    expect(reloaded.state.any((note) => note.id == 'note-0'), isFalse);
    reloaded.dispose();
  });

  testWidgets('two earned ads unlock one editor session and are then consumed',
      (tester) async {
    final ads = _EarnedAds();
    final container = await mount(tester, ads: ads);
    await tester.tap(find.text('Search notes with Pro'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Closing the editor ends the unlock'),
        findsOneWidget);
    await tester.tap(find.text('Watch ad 1 of 2'));
    await tester.pumpAndSettle();
    expect(find.text('1/2 ads completed'), findsOneWidget);
    await tester.tap(find.text('Watch ad 2 of 2'));
    await tester.pumpAndSettle();
    expect(ads.calls, 2);
    expect(find.byType(TextField), findsOneWidget);
    expect(container.read(rewardedFeatureAccessProvider),
        isNot(contains(PremiumFeature.savedTemplates)));
    expect(
        tester
            .widget<ListView>(find.byType(ListView))
            .childrenDelegate
            .estimatedChildCount,
        10);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    expect(
        container
            .read(premiumPolicyProvider)
            .canUse(PremiumFeature.savedTemplates),
        isFalse);
  });

  testWidgets('free-launch builds retain full history access', (tester) async {
    await mount(tester, freeLaunch: true);
    expect(find.byType(TextField), findsOneWidget);
    expect(
        tester
            .widget<ListView>(find.byType(ListView))
            .childrenDelegate
            .estimatedChildCount,
        10);
  });

  testWidgets(
      'search has an empty state and fits a narrow phone with larger text',
      (tester) async {
    await mount(tester, pro: true);
    await tester.binding.setSurfaceSize(const Size(320, 568));
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.enterText(find.byType(TextField), 'not present');
    await tester.pumpAndSettle();
    expect(find.text('No matching notes. Try another search.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
