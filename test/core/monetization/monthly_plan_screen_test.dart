import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:surveycam/core/monetization/billing_client.dart';
import 'package:surveycam/core/monetization/billing_controller.dart';
import 'package:surveycam/core/monetization/billing_models.dart';
import 'package:surveycam/core/monetization/entitlement_storage.dart';
import 'package:surveycam/core/monetization/premium_config.dart';
import 'package:surveycam/core/monetization/pro_upgrade_screen.dart';
import 'package:surveycam/core/monetization/purchase_verifier.dart';

// Run with --dart-define=SURVEYCAM_FREE_LAUNCH_MODE=false for the paid UI.
void main() {
  testWidgets('monthly selection updates price, terms, and Play checkout',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final client = _Client();
    final controller = BillingController(
        client: client, verifier: _Verifier(), storage: _Storage());
    await controller.initialize();
    await tester.pumpWidget(ProviderScope(
      overrides: [billingControllerProvider.overrideWith((ref) => controller)],
      child: const MaterialApp(home: ProUpgradeScreen()),
    ));
    await tester.pumpAndSettle();
    final monthly = find.byKey(const Key('pro-plan-monthly25'));
    await tester.scrollUntilVisible(monthly, 200);
    await tester.tap(monthly);
    await tester.pumpAndSettle();
    expect(
        controller.state.product?.basePlanId, PremiumConfig.monthlyBasePlanId);
    expect(find.textContaining('No free trial'), findsOneWidget);
    expect(find.textContaining('Join by'), findsNothing);
    expect(tester.takeException(), isNull);
    final cta = find.byKey(const Key('pro-primary-cta'));
    await tester.scrollUntilVisible(cta, 250);
    await tester.pumpAndSettle();
    expect(find.text('Subscribe for ₹25.00 per month'), findsOneWidget);
    await tester.tap(cta);
    await tester.pump();
    expect(client.purchased?.basePlanId, PremiumConfig.monthlyBasePlanId);
    expect(client.purchased?.offerToken, 'monthly-token');
    expect(tester.takeException(), isNull);
  }, skip: PremiumConfig.freeLaunchMode);

  testWidgets('subscriber is directed to Play without guessing their plan',
      (tester) async {
    final client = _Client();
    final controller = BillingController(
        client: client, verifier: _Verifier(), storage: _Storage());
    await controller.initialize();
    final billing = controller.state.copyWith(isPro: true);
    controller.dispose();
    await tester.pumpWidget(ProviderScope(
        child: MaterialApp(
      home: ProUpgradeScreen(billingOverride: billing),
    )));
    await tester.pumpAndSettle();
    expect(find.text('SurveyCam Pro · Annual'), findsNothing);
    expect(find.byKey(const Key('pro-plan-monthly25')), findsNothing);
    expect(find.text('SurveyCam Pro'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}

BillingProduct _plan(bool monthly) => BillingProduct(
      id: PremiumConfig.proProductId,
      title: 'Pro',
      description: 'Pro',
      displayPrice: monthly ? '₹25.00' : '₹0.00',
      currencyCode: 'INR',
      basePlanId: monthly
          ? PremiumConfig.monthlyBasePlanId
          : PremiumConfig.annualBasePlanId,
      offerId: monthly ? null : PremiumConfig.launchOfferId,
      offerToken: monthly ? 'monthly-token' : 'annual-trial-token',
      hasFreeTrial: !monthly,
      freeTrialPeriod: monthly ? null : 'P1Y',
      renewalPrice: monthly ? '₹25.00' : '₹199.00',
      renewalPeriod: monthly ? 'P1M' : 'P1Y',
      storeDetails: Object(),
    );

class _Client implements BillingClient {
  BillingProduct? purchased;
  @override
  bool get isSupported => true;
  @override
  Stream<List<StorePurchase>> get purchaseStream => const Stream.empty();
  @override
  Future<bool> isAvailable() async => true;
  @override
  Future<List<BillingProduct>> queryProducts(Set<String> productIds) async =>
      [_plan(false), _plan(true)];
  @override
  Future<List<StorePurchase>> restorePurchases() async => [];
  @override
  Future<bool> purchase(BillingProduct product,
      {StorePurchase? replacing}) async {
    purchased = product;
    return true;
  }

  @override
  Future<void> completePurchase(StorePurchase purchase) async {}
}

class _Verifier implements PurchaseVerifier {
  @override
  bool get isConfigured => true;
  @override
  String? get configurationMessage => null;
  @override
  Future<PurchaseVerificationResult> verify(StorePurchase purchase) =>
      throw UnimplementedError();
}

class _Storage implements EntitlementStorage {
  @override
  Future<CachedEntitlement?> load() async => null;
  @override
  Future<void> clear() async {}
  @override
  Future<void> save(CachedEntitlement entitlement) async {}
}
