import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import 'premium_feature.dart';
import 'premium_config.dart';

/// Rewarded unlocks intentionally live only for the current app process.
/// A Pro purchase remains the only persistent, ad-free entitlement.
final rewardedFeatureAccessProvider =
    StateProvider<Set<PremiumFeature>>((ref) => <PremiumFeature>{});

/// Partial ad progress, like unlocks, lasts for the current app process.
final rewardedAdProgressProvider =
    NotifierProvider<RewardedAdProgress, Map<PremiumFeature, int>>(
  RewardedAdProgress.new,
);

class RewardedAdProgress extends Notifier<Map<PremiumFeature, int>> {
  @override
  Map<PremiumFeature, int> build() => {};

  /// Call only for an earned reward, never for a skipped or unavailable ad.
  /// Returns true once this feature is unlocked for one use.
  bool recordEarnedAd(PremiumFeature feature) {
    final current = ref.read(rewardedFeatureAccessProvider);
    if (current.contains(feature)) return true;

    final completed = (state[feature] ?? 0) + 1;
    if (completed < PremiumConfig.rewardedAdsRequired) {
      state = {...state, feature: completed};
      return false;
    }

    state = {...state}..remove(feature);
    ref.read(rewardedFeatureAccessProvider.notifier).state = {
      ...current,
      feature,
    };
    return true;
  }
}

void consumeRewardedFeature(WidgetRef ref, PremiumFeature feature) {
  final current = ref.read(rewardedFeatureAccessProvider);
  if (!current.contains(feature)) return;
  ref.read(rewardedFeatureAccessProvider.notifier).state = {
    for (final item in current)
      if (item != feature) item,
  };
}
