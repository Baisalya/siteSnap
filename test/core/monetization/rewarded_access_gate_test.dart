import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:surveycam/core/monetization/monetization_market.dart';
import 'package:surveycam/core/monetization/premium_access_gate.dart';
import 'package:surveycam/core/monetization/premium_feature.dart';
import 'package:surveycam/core/monetization/premium_policy.dart';
import 'package:surveycam/core/monetization/rewarded_ad_service.dart';
import 'package:surveycam/core/monetization/rewarded_capture_access.dart';
import 'package:surveycam/core/monetization/rewarded_feature_access.dart';

class _FakeRewardedAds extends RewardedAdService {
  _FakeRewardedAds(this.outcomes);

  final List<RewardedAdOutcome> outcomes;
  int calls = 0;

  @override
  Future<RewardedAdOutcome> show() async => outcomes[calls++];
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('two ads unlock only their feature and the next use needs two again',
      () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final progress = container.read(rewardedAdProgressProvider.notifier);

    expect(progress.recordEarnedAd(PremiumFeature.pdfReports), isFalse);
    expect(container.read(rewardedFeatureAccessProvider), isEmpty);
    expect(progress.recordEarnedAd(PremiumFeature.overlayColors), isFalse);
    expect(progress.recordEarnedAd(PremiumFeature.pdfReports), isTrue);
    expect(container.read(rewardedFeatureAccessProvider), {
      PremiumFeature.pdfReports,
    });
    expect(container.read(rewardedAdProgressProvider), {
      PremiumFeature.overlayColors: 1,
    });

    // Simulate spending the one-use export through the existing access state.
    container.read(rewardedFeatureAccessProvider.notifier).state = {};
    expect(progress.recordEarnedAd(PremiumFeature.pdfReports), isFalse);
    expect(container.read(rewardedFeatureAccessProvider), isEmpty);
    expect(progress.recordEarnedAd(PremiumFeature.pdfReports), isTrue);
  });

  Future<void> mountGate(
    WidgetTester tester,
    ProviderContainer container,
    List<bool> results, {
    PremiumFeature feature = PremiumFeature.pdfReports,
  }) async {
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: Scaffold(
          body: Consumer(builder: (context, ref, _) {
            return TextButton(
              onPressed: () async {
                results.add(await requestPremiumFeatureAccess(
                  context: context,
                  ref: ref,
                  feature: feature,
                ));
              },
              child: const Text('Use feature'),
            );
          }),
        ),
      ),
    ));
    await tester.tap(find.text('Use feature'));
    await tester.pumpAndSettle();
  }

  ProviderContainer createContainer(_FakeRewardedAds ads,
      {bool freeLaunch = false, bool pro = false}) {
    return ProviderContainer(overrides: [
      rewardedAdServiceProvider.overrideWithValue(ads),
      monetizationMarketProvider.overrideWith((ref) async {
        return MonetizationMarket.india;
      }),
      premiumPolicyProvider.overrideWith((ref) => PremiumPolicy(
            freeLaunchMode: freeLaunch,
            userHasProPurchase: pro,
            rewardedFeatures: ref.watch(rewardedFeatureAccessProvider),
          )),
    ]);
  }

  testWidgets('gate waits for two ads then grants one export', (tester) async {
    final ads = _FakeRewardedAds([
      RewardedAdOutcome.earned,
      RewardedAdOutcome.earned,
    ]);
    final container = createContainer(ads);
    addTearDown(container.dispose);
    final results = <bool>[];
    await mountGate(tester, container, results);
    expect(find.text('0/2 ads completed'), findsOneWidget);
    expect(find.textContaining('Watch 2 rewarded ads'), findsOneWidget);

    await tester.tap(find.text('Watch ad 1 of 2'));
    await tester.pumpAndSettle();
    expect(results, isEmpty);
    expect(
        container.read(premiumPolicyProvider).canUse(PremiumFeature.pdfReports),
        isFalse);
    expect(find.text('1/2 ads completed'), findsOneWidget);

    await tester.tap(find.text('Watch ad 2 of 2'));
    await tester.pumpAndSettle();
    expect(results, [true]);
    expect(ads.calls, 2);
    expect(
        container.read(premiumPolicyProvider).canUse(PremiumFeature.pdfReports),
        isTrue);
    expect(
        find.text('PDF proof reports unlocked for one use.'), findsOneWidget);
  });

  for (final interrupted in [
    RewardedAdOutcome.dismissed,
    RewardedAdOutcome.unavailable,
  ]) {
    testWidgets('$interrupted retains first ad and retry needs only one more',
        (tester) async {
      final ads = _FakeRewardedAds([
        RewardedAdOutcome.earned,
        interrupted,
        RewardedAdOutcome.earned,
      ]);
      final container = createContainer(ads);
      addTearDown(container.dispose);
      final results = <bool>[];
      await mountGate(tester, container, results);
      await tester.tap(find.text('Watch ad 1 of 2'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Watch ad 2 of 2'));
      await tester.pumpAndSettle();
      expect(results, [false]);
      expect(container.read(rewardedFeatureAccessProvider), isEmpty);
      expect(container.read(rewardedAdProgressProvider), {
        PremiumFeature.pdfReports: 1,
      });

      await tester.tap(find.text('Use feature'));
      await tester.pumpAndSettle();
      expect(find.text('1/2 ads completed'), findsOneWidget);
      await tester.tap(find.text('Watch ad 2 of 2'));
      await tester.pumpAndSettle();
      expect(results, [false, true]);
      expect(ads.calls, 3);
    });
  }

  testWidgets('cancel after first ad retains progress for a single capture',
      (tester) async {
    final ads = _FakeRewardedAds([
      RewardedAdOutcome.earned,
      RewardedAdOutcome.earned,
    ]);
    final container = createContainer(ads);
    addTearDown(container.dispose);
    final results = <bool>[];
    await mountGate(tester, container, results,
        feature: PremiumFeature.overlayColors);
    await tester.tap(find.text('Watch ad 1 of 2'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(results, [false]);
    expect(container.read(rewardedFeatureAccessProvider), isEmpty);

    await tester.tap(find.text('Use feature'));
    await tester.pumpAndSettle();
    expect(find.text('1/2 ads completed'), findsOneWidget);
    await tester.tap(find.text('Watch ad 2 of 2'));
    await tester.pumpAndSettle();
    expect(results, [false, true]);
    expect(find.text('premium overlay colors unlocked for one capture.'),
        findsOneWidget);

    await container
        .read(rewardedCaptureAccessProvider)
        .consumeSuccessfulPhoto();
    expect(container.read(rewardedFeatureAccessProvider), isEmpty);
    await tester.tap(find.text('Use feature'));
    await tester.pumpAndSettle();
    expect(find.text('0/2 ads completed'), findsOneWidget);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
  });

  for (final pro in [false, true]) {
    testWidgets('${pro ? 'Pro' : 'free launch'} access bypasses ads',
        (tester) async {
      final ads = _FakeRewardedAds([]);
      final container = createContainer(ads, freeLaunch: !pro, pro: pro);
      addTearDown(container.dispose);
      final results = <bool>[];
      await mountGate(tester, container, results);
      expect(results, [true]);
      expect(ads.calls, 0);
    });
  }
}
