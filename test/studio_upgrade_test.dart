import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:surveycam/core/monetization/business_screen.dart';
import 'package:surveycam/core/monetization/pro_upgrade_screen.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:surveycam/core/monetization/billing_models.dart';
import 'package:surveycam/core/monetization/business.dart';
import 'package:surveycam/core/monetization/play_billing_client.dart';
import 'package:surveycam/core/monetization/premium_policy.dart';
import 'package:surveycam/core/monetization/studio_plans.dart';
import 'package:surveycam/features/overlay/domain/overlay_settings.dart';

BillingProduct product(bool year, {bool sale = false, String? other}) =>
    BillingProduct(
        id: 'surveycam_studio',
        title: 'Studio',
        description: '',
        displayPrice: '',
        currencyCode: 'INR',
        basePlanId: year ? 'annual499' : 'monthly49',
        offerId:
            other ?? (sale ? (year ? 'pro-year-149' : 'pro-month-10') : null),
        offerToken: 'token',
        hasFreeTrial: false,
        freeTrialPeriod: null,
        renewalPrice: year ? '₹499' : '₹49',
        renewalPeriod: year ? 'P1Y' : 'P1M',
        singleIntroPrice: sale ? (year ? '₹149' : '₹10') : null,
        storeDetails: 1);

class _DemoTeam extends BusinessController {
  _DemoTeam() : super(null) {
    ready = true;
  }
  bool ready = false;
  @override
  bool get configured => ready;
  @override
  Future<void> refresh({bool catalog = false}) async {}
}

void main() {
  testWidgets(
      'premium tabs separate individual and team plans on narrow screens',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(ProviderScope(
        overrides: [businessProvider.overrideWith((ref) => _DemoTeam())],
        child: const MaterialApp(
            home: ProUpgradeScreen(
                billingOverride: BillingState(isInitializing: false)))));
    await tester.pump();
    expect(find.text('SurveyCam Pro'), findsWidgets);
    await tester.tap(find.text('Business'));
    await tester.pumpAndSettle();
    expect(find.text('One brand for every site'), findsOneWidget);
    expect(find.text('SurveyCam Pro'), findsNothing);
    await tester.scrollUntilVisible(find.text('Join with a team code'),120);
    expect(find.text('Join with a team code'), findsOneWidget);
    await tester.tap(find.text('Personal'));
    await tester.pump();
    await tester.scrollUntilVisible(find.text('SurveyCam Studio'),120);
    expect(find.text('SurveyCam Studio'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
      'business dashboard counts reserved seats and distinguishes joined staff',
      (tester) async {
    final admin = _DemoTeam()
      ..team = {
        'expires':
            DateTime.now().add(const Duration(days: 1)).millisecondsSinceEpoch,
        'company': 'Sample Works',
        'project': 'Plant 2',
        'template': 'site',
        'seats': 5,
        'members': [
          {'label': 'Engineer', 'joined': 1},
          {'label': 'Surveyor', 'joined': 0}
        ]
      };
    await tester.pumpWidget(ProviderScope(
        overrides: [businessProvider.overrideWith((ref) => admin)],
        child: const MaterialApp(home: BusinessScreen())));
    await tester.pumpAndSettle();
    expect(find.text('2 of 5 employee seats used'), findsOneWidget);
    expect(find.text('Invite pending'), findsOneWidget);
    expect(find.text('Linked'), findsOneWidget);
    await tester.tap(find.byTooltip('Release seat').first);
    await tester.pumpAndSettle();
    expect(find.text('Release this seat?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Engineer'), findsOneWidget);
  });
  final catalog = [
    for (final y in [true, false]) ...[product(y, sale: true), product(y)]
  ];
  test('only matching paid Pro period and Play offer qualify', () {
    for (final old in [null, 'trial', 'unknown']) {
      expect(studioChoices(catalog, old).map((p) => p.offerId), [null, null]);
    }
    expect(studioChoices(catalog, 'monthly25').map((p) => p.offerId),
        ['pro-month-10', null]);
    expect(studioChoices(catalog, 'annual199').map((p) => p.offerId),
        ['pro-year-149', null]);
    expect(studioChoices([product(true, sale: true)], 'annual199'), isEmpty);
    expect(
        studioChoices(
                [product(false), product(false, sale: true, other: 'wrong')],
                'monthly25')
            .single
            .offerId,
        isNull);
  });
  test('one up-front period must be followed by a higher recurring price', () {
    PricingPhaseWrapper phase(String period, int amount,
            {bool repeat = false}) =>
        PricingPhaseWrapper(
            billingCycleCount: 0,
            billingPeriod: period,
            formattedPrice: '₹$amount',
            priceAmountMicros: amount * 1000000,
            priceCurrencyCode: 'INR',
            recurrenceMode: repeat
                ? RecurrenceMode.infiniteRecurring
                : RecurrenceMode.nonRecurring);
    final annual = phase('P1Y', 499, repeat: true);
    expect(studioIntroPrice([phase('P12M', 149), annual]), '₹149');
    expect(studioIntroPrice([phase('P1M', 10), phase('P1M', 49, repeat: true)]),
        '₹10');
    for (final bad in [
      phase('P1M', 10),
      phase('P1Y', 0),
      phase('P1Y', 499),
      phase('P1Y', 149, repeat: true)
    ]) {
      expect(studioIntroPrice([bad, annual]), isNull);
    }
  });
  test(
      'business overlays preserve original personal settings and survive save jobs',
      () {
    const s = OverlaySettings(watermarkText: 'My own', studioTitle: 'Personal');
    final team = teamSettings(
        s,
        {
          'template': 'metrics',
          'label': 'E12',
          'company': 'Team',
          'project': 'Bridge'
        },
        'logo.png');
    final saved = OverlaySettings.fromJson(team.toJson());
    expect(saved.teamLine, 'Bridge · E12');
    expect(saved.template, StudioTemplate.metrics);
    expect(saved.studioTitle, 'Team');
    expect(s.studioTitle, 'Personal');
    expect(saved.watermarkText, 'My own');
    expect(
        const PremiumPolicy(freeLaunchMode: false, hasBusiness: true)
            .canBrandStudio,
        isTrue);
  });
  for (final y in [false, true]) {
    testWidgets('clear renewal and struck price annual=$y', (tester) async {
      final plan = product(y, sale: true);
      await tester
          .pumpWidget(MaterialApp(home: Scaffold(body: StudioPrice(plan))));
      expect(
          tester.widget<Text>(find.text(plan.renewalPrice)).style!.decoration,
          TextDecoration.lineThrough);
      expect(find.text('${plan.singleIntroPrice} today'), findsOneWidget);
      expect(
          find.text(
              'Then ${plan.renewalPrice}/${y ? 'year' : 'month'} until cancelled'),
          findsOneWidget);
    });
  }
}
