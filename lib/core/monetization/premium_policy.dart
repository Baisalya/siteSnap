import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'billing_controller.dart';
import 'business.dart';
import 'premium_feature.dart';
import 'premium_config.dart';
import 'rewarded_feature_access.dart';

class PremiumPolicy {
  const PremiumPolicy({
    this.freeLaunchMode = true,
    this.userHasProPurchase = false,
    this.userHasStudioPurchase = false,
    this.hasBusiness = false,
    this.rewardedFeatures = const <PremiumFeature>{},
  });

  final bool freeLaunchMode;
  final bool userHasProPurchase;
  final bool userHasStudioPurchase;
  final bool hasBusiness;
  // Pro and rewarded access apply only to the original branding presets.
  bool get canCaptureStudio => userHasStudioPurchase || hasBusiness;
  bool get canBrandStudio => canCaptureStudio;
  bool get canUseVisitTools => canBrandStudio;
  bool get canResizeStudio => canCaptureStudio;
  final Set<PremiumFeature> rewardedFeatures;

  bool get isPro => userHasProPurchase || canBrandStudio;

  bool canUse(PremiumFeature feature) {
    if (freeLaunchMode) return true;
    return isPro || rewardedFeatures.contains(feature);
  }
}

final premiumPolicyProvider = Provider<PremiumPolicy>((ref) {
  if (PremiumConfig.freeLaunchMode) {
    // Avoid starting the billing client during the free launch. This keeps the
    // camera startup path small until monetization is deliberately enabled.
    return const PremiumPolicy(freeLaunchMode: true);
  }
  final billing = ref.watch(billingControllerProvider);
  final rewardedFeatures = ref.watch(rewardedFeatureAccessProvider);
  return PremiumPolicy(
    freeLaunchMode: PremiumConfig.freeLaunchMode,
    userHasProPurchase: billing.isPro,
    hasBusiness: ref.watch(businessProvider.select((b) => b.active)),
    userHasStudioPurchase:
        ref.watch(studioBillingProvider.select((s) => s.isPro)),
    rewardedFeatures: rewardedFeatures,
  );
});
