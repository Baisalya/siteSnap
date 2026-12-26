import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:surveycam/core/monetization/billing_models.dart';
import 'package:surveycam/core/monetization/premium_config.dart';
import 'package:surveycam/core/monetization/pro_upgrade_screen.dart';

void main() {
  testWidgets('Pro screen fits a compact phone and explains free colors',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: ProUpgradeScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Pro is included'), findsOneWidget);
    await tester.scrollUntilVisible(
        find.textContaining('Classic in black or white'), 160);
    expect(find.textContaining('Classic in black or white'), findsOneWidget);
    expect(find.textContaining('Choose Studio or Business'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(
      find.text('Pro overlay colors'),
      260,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Pro overlay colors'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(
      find.byKey(const Key('pro-primary-cta')),
      320,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('pro-primary-cta')), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, skip: !PremiumConfig.freeLaunchMode);

  testWidgets('paid price loading fits a compact phone', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const ProviderScope(
      child:
          MaterialApp(home: ProUpgradeScreen(billingOverride: BillingState())),
    ));
    await tester.pump();
    expect(find.text('Loading Google Play price…'), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, skip: PremiumConfig.freeLaunchMode);

  testWidgets('the open-ended Play trial shows its duration without a deadline',
      (tester) async {
    final product = BillingProduct(
      id: PremiumConfig.proProductId,
      title: 'SurveyCam Pro',
      description: 'Professional field workflow',
      displayPrice: '₹199.00',
      currencyCode: 'INR',
      basePlanId: PremiumConfig.annualBasePlanId,
      offerId: PremiumConfig.launchOfferId,
      offerToken: 'test-offer-token',
      hasFreeTrial: true,
      freeTrialPeriod: 'P2M',
      renewalPrice: '₹199.00',
      renewalPeriod: 'P1Y',
      storeDetails: Object(),
    );
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        home: ProUpgradeScreen(
          billingOverride: BillingState(
            isInitializing: false,
            storeAvailable: true,
            verificationConfigured: true,
            product: product,
          ),
        ),
      ),
    ));

    expect(find.text('2 months free'), findsOneWidget);
    expect(find.text('FREE TRIAL'), findsOneWidget);
    expect(find.textContaining('Join by'), findsNothing);
    expect(find.textContaining('limited'), findsNothing);
  },
      skip: PremiumConfig.freeLaunchMode ||
          PremiumConfig.launchOfferEndsAtIso.isNotEmpty);

  testWidgets('active subscriber sees professional membership details',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final product = BillingProduct(
      id: PremiumConfig.proProductId,
      title: 'SurveyCam Pro',
      description: 'Professional field workflow',
      displayPrice: '₹199.00',
      currencyCode: 'INR',
      basePlanId: PremiumConfig.annualBasePlanId,
      offerId: PremiumConfig.launchOfferId,
      offerToken: 'test-offer-token',
      hasFreeTrial: true,
      freeTrialPeriod: 'P1Y',
      renewalPrice: '₹199.00',
      renewalPeriod: 'P1Y',
      storeDetails: Object(),
    );
    final billing = BillingState(
      isInitializing: false,
      storeAvailable: true,
      isPro: true,
      verificationConfigured: true,
      entitlementSource: EntitlementSource.playStore,
      entitlementExpiresAt: DateTime(2027, 8, 8),
      product: product,
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: ProUpgradeScreen(billingOverride: billing),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('pro-membership-details')), findsOneWidget);
    expect(find.byKey(const Key('pro-membership-status')), findsOneWidget);
    expect(find.text('Membership details'), findsOneWidget);
    expect(find.text('SurveyCam Pro · Annual'), findsOneWidget);
    expect(find.text('Google Play verified'), findsOneWidget);
    expect(find.text('Active through 8 Aug 2027'), findsOneWidget);
    expect(find.textContaining('Join by'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
