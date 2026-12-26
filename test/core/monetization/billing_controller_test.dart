import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:surveycam/core/monetization/billing_client.dart';
import 'package:surveycam/core/monetization/business.dart';
import 'package:surveycam/core/monetization/billing_controller.dart';
import 'package:surveycam/core/monetization/billing_models.dart';
import 'package:surveycam/core/monetization/entitlement_storage.dart';
import 'package:surveycam/core/monetization/premium_config.dart';
import 'package:surveycam/core/monetization/purchase_verifier.dart';

final _now = DateTime.utc(2026, 8, 8, 12);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('verified restored subscription grants and acknowledges Pro', () async {
    final purchase = _purchase(
      status: StorePurchaseStatus.restored,
      pendingCompletePurchase: true,
    );
    final client = _FakeBillingClient(restored: [purchase]);
    final storage = _MemoryEntitlementStorage();
    final controller = BillingController(
      client: client,
      verifier: _FakeVerifier(active: true),
      storage: storage,
      now: () => _now,
    );
    addTearDown(controller.dispose);
    addTearDown(client.dispose);

    await controller.initialize();

    expect(controller.state.isPro, isTrue);
    expect(controller.state.entitlementSource, EntitlementSource.playStore);
    expect(
      controller.state.entitlementExpiresAt,
      _now.add(const Duration(days: 365)),
    );
    expect(client.completed, [purchase]);
    expect(storage.value?.isActive, isTrue);
    expect(storage.value?.verifiedAt, _now);
  });

  test('invalid server verification never grants or acknowledges Pro',
      () async {
    final purchase = _purchase(
      status: StorePurchaseStatus.purchased,
      pendingCompletePurchase: true,
    );
    final client = _FakeBillingClient(restored: [purchase]);
    final controller = BillingController(
      client: client,
      verifier: _FakeVerifier(active: false),
      storage: _MemoryEntitlementStorage(),
      now: () => _now,
    );
    addTearDown(controller.dispose);
    addTearDown(client.dispose);

    await controller.initialize();

    expect(controller.state.isPro, isFalse);
    expect(client.completed, isEmpty);
    expect(controller.state.error, contains('not active'));
  });

  test('pending purchase does not unlock Pro', () async {
    final client = _FakeBillingClient(
      restored: [_purchase(status: StorePurchaseStatus.pending)],
    );
    final controller = BillingController(
      client: client,
      verifier: _FakeVerifier(active: true),
      storage: _MemoryEntitlementStorage(),
      now: () => _now,
    );
    addTearDown(controller.dispose);
    addTearDown(client.dispose);

    await controller.initialize();

    expect(controller.state.isPro, isFalse);
    expect(controller.state.purchasePending, isTrue);
  });

  test('definitive empty restore revokes a cached entitlement', () async {
    final storage = _MemoryEntitlementStorage(
      CachedEntitlement(
        isActive: true,
        verifiedAt: _now.subtract(const Duration(hours: 1)),
      ),
    );
    final client = _FakeBillingClient();
    final controller = BillingController(
      client: client,
      verifier: _FakeVerifier(active: true),
      storage: storage,
      now: () => _now,
    );
    addTearDown(controller.dispose);
    addTearDown(client.dispose);

    await controller.initialize();

    expect(controller.state.isPro, isFalse);
    expect(storage.value, isNull);
  });

  test('temporary Play outage preserves a fresh cached entitlement', () async {
    final storage = _MemoryEntitlementStorage(
      CachedEntitlement(
        isActive: true,
        verifiedAt: _now.subtract(const Duration(days: 1)),
      ),
    );
    final client = _FakeBillingClient(available: false);
    final controller = BillingController(
      client: client,
      verifier: _FakeVerifier(active: true),
      storage: storage,
      now: () => _now,
    );
    addTearDown(controller.dispose);
    addTearDown(client.dispose);

    await controller.initialize();

    expect(controller.state.isPro, isTrue);
    expect(controller.state.entitlementSource, EntitlementSource.cached);
    expect(storage.value, isNotNull);
  });

  test('temporary verification outage during restore preserves cached Pro',
      () async {
    final storage = _MemoryEntitlementStorage(
      CachedEntitlement(
        isActive: true,
        verifiedAt: _now.subtract(const Duration(days: 1)),
      ),
    );
    final client = _FakeBillingClient(
      restored: [_purchase(status: StorePurchaseStatus.restored)],
    );
    final controller = BillingController(
      client: client,
      verifier: const _FakeVerifier(active: false, definitive: false),
      storage: storage,
      now: () => _now,
    );
    addTearDown(controller.dispose);
    addTearDown(client.dispose);

    await controller.initialize();
    await controller.restore();

    expect(controller.state.isPro, isTrue);
    expect(controller.state.entitlementSource, EntitlementSource.cached);
    expect(storage.value, isNotNull);
  });

  testWidgets('cached Pro expires while the app stays open', (tester) async {
    var clock = _now;
    final storage = _MemoryEntitlementStorage(CachedEntitlement(
      isActive: true,
      verifiedAt: clock,
      expiresAt: clock.add(const Duration(seconds: 1)),
    ));
    final client = _FakeBillingClient(available: false);
    final controller = BillingController(
      client: client,
      verifier: const _FakeVerifier(active: true),
      storage: storage,
      now: () => clock,
    );
    addTearDown(controller.dispose);
    addTearDown(client.dispose);
    await tester.pump();
    expect(controller.state.isPro, isTrue);

    clock = clock.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    expect(controller.state.isPro, isFalse);
    expect(controller.state.entitlementSource, EntitlementSource.none);
    expect(controller.state.entitlementExpiresAt, isNull);
    expect(storage.value, isNull);
  });

  testWidgets('expiry stops access during an in-flight verification',
      (tester) async {
    var clock = _now;
    final verification = Completer<PurchaseVerificationResult>();
    final storage = _MemoryEntitlementStorage(CachedEntitlement(
      isActive: true,
      verifiedAt: clock,
      expiresAt: clock.add(const Duration(seconds: 1)),
    ));
    final client = _FakeBillingClient(available: false);
    final controller = BillingController(
      client: client,
      verifier: _SequenceVerifier([verification.future]),
      storage: storage,
      now: () => clock,
    );
    addTearDown(controller.dispose);
    addTearDown(client.dispose);
    await tester.pump();
    client.emit([_purchase(status: StorePurchaseStatus.restored)]);
    await tester.pump();

    clock = clock.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(controller.state.isPro, isFalse);

    // The server snapshot was active when requested, but expired in transit.
    verification.complete(PurchaseVerificationResult(
      isValid: true,
      isActive: true,
      expiresAt: _now.add(const Duration(seconds: 1)),
    ));
    await tester.pump();
    expect(controller.state.isPro, isFalse);
    expect(storage.value, isNull);
  });

  testWidgets('offline grace cannot outlive its deadline in an open session',
      (tester) async {
    var clock = _now;
    final storage = _MemoryEntitlementStorage(CachedEntitlement(
      isActive: true,
      verifiedAt: clock
          .subtract(PremiumConfig.offlineEntitlementGrace)
          .add(const Duration(seconds: 1)),
    ));
    final client = _FakeBillingClient(available: false);
    final controller = BillingController(
      client: client,
      verifier: const _FakeVerifier(active: true),
      storage: storage,
      now: () => clock,
    );
    addTearDown(controller.dispose);
    addTearDown(client.dispose);
    await tester.pump();
    expect(controller.state.isPro, isTrue);

    clock = clock.add(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 2));

    expect(controller.state.isPro, isFalse);
    expect(storage.value, isNull);
  });

  testWidgets('resume rechecks expiry before the suspended timer runs',
      (tester) async {
    var clock = _now;
    final storage = _MemoryEntitlementStorage(CachedEntitlement(
      isActive: true,
      verifiedAt: clock,
      expiresAt: clock.add(const Duration(hours: 1)),
    ));
    final client = _FakeBillingClient(available: false);
    final controller = BillingController(
      client: client,
      verifier: const _FakeVerifier(active: true),
      storage: storage,
      now: () => clock,
    );
    addTearDown(controller.dispose);
    addTearDown(client.dispose);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    clock = clock.add(const Duration(hours: 2));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();

    expect(controller.state.isPro, isFalse);
    expect(storage.value, isNull);
  });

  testWidgets('verified renewal replaces the previous expiry timer',
      (tester) async {
    var clock = _now;
    final storage = _MemoryEntitlementStorage();
    final client = _FakeBillingClient(
      restored: [_purchase(status: StorePurchaseStatus.restored)],
    );
    final controller = BillingController(
      client: client,
      verifier: _SequenceVerifier([
        PurchaseVerificationResult(
          isValid: true,
          isActive: true,
          expiresAt: clock.add(const Duration(seconds: 1)),
        ),
        PurchaseVerificationResult(
          isValid: true,
          isActive: true,
          expiresAt: clock.add(const Duration(hours: 1)),
        ),
      ]),
      storage: storage,
      now: () => clock,
    );
    addTearDown(controller.dispose);
    addTearDown(client.dispose);
    await tester.pump();
    clock = clock.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    expect(controller.state.isPro, isTrue);
    expect(controller.state.entitlementExpiresAt,
        _now.add(const Duration(hours: 1)));
    expect(storage.value?.verifiedAt, clock);

    client.available = false;
    clock = _now.add(const Duration(hours: 1));
    await tester.pump(const Duration(hours: 1));
    expect(controller.state.isPro, isFalse);
    expect(storage.value, isNull);
  });

  for (final definitive in [true, false]) {
    test('inactive stream update ${definitive ? 'revokes' : 'preserves'} Pro',
        () async {
      final storage = _MemoryEntitlementStorage(CachedEntitlement(
        isActive: true,
        verifiedAt: _now,
        expiresAt: _now.add(const Duration(days: 1)),
      ));
      final client = _FakeBillingClient(available: false);
      final controller = BillingController(
        client: client,
        verifier: _FakeVerifier(active: false, definitive: definitive),
        storage: storage,
        now: () => _now,
      );
      addTearDown(controller.dispose);
      addTearDown(client.dispose);
      await controller.initialize();
      expect(controller.state.isPro, isTrue);

      client.emit([_purchase(status: StorePurchaseStatus.restored)]);
      await pumpEventQueue();

      expect(controller.state.isPro, !definitive);
      expect(storage.value == null, definitive);
      expect(controller.state.entitlementSource,
          definitive ? EntitlementSource.none : EntitlementSource.cached);
      expect(client.completed, isEmpty);
    });
  }

  for (final activeFirst in [true, false]) {
    test('active token wins a mixed batch, activeFirst=$activeFirst', () async {
      final active = PurchaseVerificationResult(
        isValid: true,
        isActive: true,
        expiresAt: _now.add(const Duration(days: 1)),
      );
      const inactive = PurchaseVerificationResult(
        isValid: false,
        isActive: false,
      );
      final client = _FakeBillingClient();
      final storage = _MemoryEntitlementStorage();
      final controller = BillingController(
        client: client,
        verifier: _SequenceVerifier(
          activeFirst ? [active, inactive] : [inactive, active],
        ),
        storage: storage,
        now: () => _now,
      );
      addTearDown(controller.dispose);
      addTearDown(client.dispose);
      await controller.initialize();

      client.emit([
        _purchase(status: StorePurchaseStatus.restored),
        _purchase(status: StorePurchaseStatus.restored),
      ]);
      await pumpEventQueue();

      expect(controller.state.isPro, isTrue);
      expect(storage.value?.isActive, isTrue);
      expect(controller.state.error, isNull);
    });
  }

  testWidgets('dispose removes the expiry timer and lifecycle observer',
      (tester) async {
    var clock = _now;
    final client = _FakeBillingClient(
      restored: [_purchase(status: StorePurchaseStatus.restored)],
    );
    final controller = BillingController(
      client: client,
      verifier: _SequenceVerifier([
        PurchaseVerificationResult(
          isValid: true,
          isActive: true,
          expiresAt: clock.add(const Duration(seconds: 1)),
        ),
      ]),
      storage: _MemoryEntitlementStorage(),
      now: () => clock,
    );
    addTearDown(client.dispose);
    await tester.pump();
    expect(client.restoreCalls, 1);

    controller.dispose();
    clock = clock.add(const Duration(seconds: 2));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 2));

    expect(client.restoreCalls, 1);
    expect(tester.takeException(), isNull);
  });

  test('configured launch offer is selected over other annual offers',
      () async {
    final desired = _product(offerId: PremiumConfig.launchOfferId);
    final client = _FakeBillingClient(
      products: [
        _product(offerId: 'another-offer'),
        desired,
      ],
    );
    final controller = BillingController(
      client: client,
      verifier: _FakeVerifier(active: true),
      storage: _MemoryEntitlementStorage(),
      now: () => _now,
    );
    addTearDown(controller.dispose);
    addTearDown(client.dispose);

    await controller.initialize();

    expect(controller.state.product, same(desired));
  });

  test('buy launches Google Play with the selected subscription offer',
      () async {
    final desired = _product(offerId: PremiumConfig.launchOfferId);
    final client = _FakeBillingClient(products: [desired]);
    final controller = BillingController(
      client: client,
      verifier: _FakeVerifier(active: true),
      storage: _MemoryEntitlementStorage(),
      now: () => _now,
    );
    addTearDown(controller.dispose);
    addTearDown(client.dispose);
    await controller.initialize();

    await controller.buyPro();

    expect(client.purchased, [desired]);
    expect(controller.state.purchasePending, isTrue);
  });

  test('monthly checkout uses its own offer token and has no annual trial',
      () async {
    final annual = _product(offerId: PremiumConfig.launchOfferId);
    final monthly = _product(
        basePlanId: PremiumConfig.monthlyBasePlanId, hasFreeTrial: false);
    final client = _FakeBillingClient(products: [monthly, annual]);
    final controller = BillingController(
        client: client,
        verifier: _FakeVerifier(active: true),
        storage: _MemoryEntitlementStorage());
    addTearDown(controller.dispose);
    addTearDown(client.dispose);
    await controller.initialize();

    expect(controller.state.product, same(annual));
    expect(controller.state.plans, [annual, monthly]);
    controller.selectPlan(PremiumConfig.monthlyBasePlanId);
    expect(controller.state.product?.hasFreeTrial, isFalse);
    await controller.buyPro();
    expect(client.purchased, [monthly]);
    expect(client.purchased.single.offerToken, monthly.offerToken);
    controller.selectPlan(PremiumConfig.annualBasePlanId);
    expect(controller.state.product, same(monthly));
  });

  test('missing monthly plan and unsupported old plans cannot be selected',
      () async {
    final annual = _product(offerId: PremiumConfig.launchOfferId);
    final client = _FakeBillingClient(products: [
      _product(basePlanId: 'annual-199'),
      annual,
      _product(
          basePlanId: PremiumConfig.monthlyBasePlanId,
          offerId: 'unexpected-trial'),
    ]);
    final controller = BillingController(
        client: client,
        verifier: _FakeVerifier(active: true),
        storage: _MemoryEntitlementStorage());
    addTearDown(controller.dispose);
    addTearDown(client.dispose);
    await controller.initialize();
    expect(controller.state.plans, [annual]);
    controller.selectPlan(PremiumConfig.monthlyBasePlanId);
    controller.selectPlan('annual-199');
    expect(controller.state.product, same(annual));
  });

  test('monthly-only region can purchase without an annual plan', () async {
    final monthly = _product(
        basePlanId: PremiumConfig.monthlyBasePlanId, hasFreeTrial: false);
    final client = _FakeBillingClient(products: [monthly]);
    final controller = BillingController(
        client: client,
        verifier: _FakeVerifier(active: true),
        storage: _MemoryEntitlementStorage());
    addTearDown(controller.dispose);
    addTearDown(client.dispose);
    await controller.initialize();
    expect(controller.state.product, same(monthly));
    await controller.buyPro();
    expect(client.purchased, [monthly]);
  });

  test('restored subscribers cannot start a second plan purchase', () async {
    final annual = _product(offerId: PremiumConfig.launchOfferId);
    final monthly = _product(
        basePlanId: PremiumConfig.monthlyBasePlanId, hasFreeTrial: false);
    final client = _FakeBillingClient(
        products: [annual, monthly],
        restored: [_purchase(status: StorePurchaseStatus.restored)]);
    final controller = BillingController(
        client: client,
        verifier: _FakeVerifier(active: true),
        storage: _MemoryEntitlementStorage());
    addTearDown(controller.dispose);
    addTearDown(client.dispose);
    await controller.initialize();
    controller.selectPlan(PremiumConfig.monthlyBasePlanId);
    await controller.buyPro();
    expect(controller.state.isPro, isTrue);
    expect(client.purchased, isEmpty);
  });

  test('cancel and resume in either order allow retry without granting Pro',
      () async {
    final client = _FakeBillingClient();
    final c = BillingController(
        client: client,
        verifier: const _FakeVerifier(active: true),
        storage: _MemoryEntitlementStorage(),
        now: () => _now);
    addTearDown(client.dispose);
    addTearDown(c.dispose);
    await c.initialize();
    for (final resumeFirst in [true, false]) {
      await c.buyPro();
      await c.buyPro();
      if (resumeFirst) {
        c.didChangeAppLifecycleState(AppLifecycleState.resumed);
        await pumpEventQueue();
        expect(c.state.purchasePending, true);
      }
      client.emit(
          [_purchase(status: StorePurchaseStatus.canceled, productId: '')]);
      await pumpEventQueue();
      if (!resumeFirst) {
        c.didChangeAppLifecycleState(AppLifecycleState.resumed);
        await pumpEventQueue();
      }
      expect(c.state.purchasePending, false);
      expect(c.state.message, 'Purchase cancelled.');
      expect(c.state.isPro, false);
    }
    expect(client.purchased.length, 2);
    expect(client.completed, isEmpty);
  });

  test(
      'a pending receipt survives refresh without activation or acknowledgement',
      () async {
    final client = _FakeBillingClient(
        restored: [_purchase(status: StorePurchaseStatus.pending)]);
    final controller = BillingController(
        client: client,
        verifier: const _FakeVerifier(active: true),
        storage: _MemoryEntitlementStorage(),
        now: () => _now);
    addTearDown(client.dispose);
    addTearDown(controller.dispose);
    await controller.initialize();
    await controller.restore();
    await controller.buyPro();
    expect(controller.state.purchasePending, true);
    expect(controller.state.message, contains('pending'));
    expect(controller.state.isPro, false);
    expect(client.purchased, isEmpty);
    expect(client.completed, isEmpty);
  });

  test(
      'Business handles blank cancellation, known errors, pending and rapid taps',
      () async {
    const id = 'surveycam_business_5';
    final plan = _product(id: id, basePlanId: 'monthly', hasFreeTrial: false);
    final client = _FakeBillingClient();
    final b = _BusinessFixture(client)..plans = [plan];
    addTearDown(client.dispose);
    addTearDown(b.dispose);
    await b.buy(plan);
    await b.buy(plan);
    expect(client.purchased.length, 1);
    expect(b.checkoutOpen, true);
    client.emit([
      _purchase(
          productId: PremiumConfig.proProductId,
          status: StorePurchaseStatus.canceled)
    ]);
    await pumpEventQueue();
    expect(b.checkoutOpen, true);
    client
        .emit([_purchase(productId: '', status: StorePurchaseStatus.canceled)]);
    await pumpEventQueue();
    expect(b.message, 'Purchase cancelled.');
    expect(b.checkoutOpen, false);
    await b.buy(plan);
    client
        .emit([_purchase(productId: id, status: StorePurchaseStatus.pending)]);
    await pumpEventQueue();
    expect(b.message, contains('pending'));
    expect(b.checkoutOpen, true);
    client.emit([_purchase(productId: id, status: StorePurchaseStatus.error)]);
    await pumpEventQueue();
    expect(b.checkoutOpen, false);
    expect(b.active, false);
    expect(client.completed, isEmpty);
    expect(client.purchased.length, 2);
  });

  testWidgets('missing checkout callback refreshes inventory and allows retry',
      (tester) async {
    final client = _FakeBillingClient();
    final c = BillingController(
        client: client,
        verifier: const _FakeVerifier(active: true),
        storage: _MemoryEntitlementStorage(),
        now: () => _now);
    await c.initialize();
    await c.buyPro();
    expect(c.state.purchasePending, true);
    await tester.pump(const Duration(seconds: 91));
    await tester.pump();
    expect(c.state.purchasePending, false);
    expect(c.state.isPro, false);
    expect(client.restoreCalls, 2);
    expect(c.state.message, contains('No completed purchase'));
    await c.buyPro();
    expect(client.purchased.length, 2);
    c.dispose();
    await client.dispose();
  });

  test('anonymous Play cancellation clears a pending purchase', () async {
    final client = _FakeBillingClient();
    final controller = BillingController(
      client: client,
      verifier: _FakeVerifier(active: true),
      storage: _MemoryEntitlementStorage(),
      now: () => _now,
    );
    addTearDown(controller.dispose);
    addTearDown(client.dispose);
    await controller.initialize();

    await controller.buyPro();
    client.emit([
      _purchase(
        status: StorePurchaseStatus.canceled,
        productId: '',
      ),
    ]);
    await pumpEventQueue();

    expect(controller.state.purchasePending, isFalse);
    expect(controller.state.message, 'Purchase cancelled.');
  });

  test('anonymous Play payment error clears a pending purchase', () async {
    final client = _FakeBillingClient();
    final controller = BillingController(
      client: client,
      verifier: _FakeVerifier(active: true),
      storage: _MemoryEntitlementStorage(),
      now: () => _now,
    );
    addTearDown(controller.dispose);
    addTearDown(client.dispose);
    await controller.initialize();

    await controller.buyPro();
    client.emit([
      _purchase(
        status: StorePurchaseStatus.error,
        productId: '',
        errorMessage: 'Payment declined.',
      ),
    ]);
    await pumpEventQueue();

    expect(controller.state.purchasePending, isFalse);
    expect(controller.state.error, 'Payment declined.');
  });

  test('anonymous terminal updates are ignored without a pending checkout',
      () async {
    final client = _FakeBillingClient();
    final controller = BillingController(
      client: client,
      verifier: _FakeVerifier(active: true),
      storage: _MemoryEntitlementStorage(),
      now: () => _now,
    );
    addTearDown(controller.dispose);
    addTearDown(client.dispose);
    await controller.initialize();

    client.emit([
      _purchase(
        status: StorePurchaseStatus.error,
        productId: '',
        errorMessage: 'Unrelated billing error.',
      ),
    ]);
    await pumpEventQueue();

    expect(controller.state.purchasePending, isFalse);
    expect(controller.state.error, isNull);
  });

  test('Studio checkout and restore are isolated from a running Pro trial',
      () async {
    const id = PremiumConfig.studioProductId;
    final client = _FakeBillingClient(products: [
      _product(offerId: PremiumConfig.launchOfferId),
      _product(id: id, basePlanId: 'annual499', hasFreeTrial: false),
      _product(id: id, basePlanId: 'monthly49', hasFreeTrial: false),
      _product(id: id, basePlanId: 'monthly25', hasFreeTrial: false),
    ], restored: [
      _purchase(status: StorePurchaseStatus.restored)
    ]);
    final pro = BillingController(
        client: client,
        verifier: const _FakeVerifier(active: true),
        storage: _MemoryEntitlementStorage(),
        now: () => _now);
    final studio = BillingController(
        studio: true,
        client: client,
        verifier: const _FakeVerifier(active: true),
        storage: _MemoryEntitlementStorage(),
        now: () => _now);
    addTearDown(client.dispose);
    addTearDown(pro.dispose);
    addTearDown(studio.dispose);
    await Future.wait([pro.initialize(), studio.initialize()]);
    expect(pro.state.isPro, isTrue);
    expect(studio.state.isPro, isFalse);
    expect(studio.state.plans.map((p) => p.basePlanId),
        ['monthly49', 'annual499']);
    studio.selectPlan('annual499');
    await studio.buySelectedPlan(
        choice: studio.state.product, replacing: client.restored.single);
    expect(client.replaced, same(client.restored.single));
    expect(client.purchased.single.id, id);
    expect(client.purchased.single.basePlanId, 'annual499');
    client.emit([
      _purchase(
          status: StorePurchaseStatus.purchased,
          productId: id,
          pendingCompletePurchase: true)
    ]);
    await pumpEventQueue();
    expect(client.completed.single.productId, id);
    expect(studio.state.isPro, isTrue);
    await studio.restore();
    expect(studio.state.isPro, isFalse);
    expect(pro.state.isPro, isTrue);
  });

  test('unsupported stores cannot grant or restore Google Play entitlement',
      () async {
    final client = _FakeBillingClient(
      supported: false,
      restored: [_purchase(status: StorePurchaseStatus.restored)],
    );
    final controller = BillingController(
      client: client,
      verifier: _FakeVerifier(active: true),
      storage: _MemoryEntitlementStorage(),
      now: () => _now,
    );
    addTearDown(controller.dispose);
    addTearDown(client.dispose);

    await controller.initialize();
    await controller.restore();

    expect(controller.state.isPro, isFalse);
    expect(controller.state.error, contains('Android only'));
  });
}

BillingProduct _product({
  String id = PremiumConfig.proProductId,
  String? offerId,
  String basePlanId = PremiumConfig.annualBasePlanId,
  bool hasFreeTrial = true,
}) {
  final monthly = basePlanId == PremiumConfig.monthlyBasePlanId;
  return BillingProduct(
    id: id,
    title: 'SurveyCam Pro',
    description: 'Pro',
    displayPrice: monthly ? '₹25.00' : '₹199.00',
    currencyCode: 'INR',
    basePlanId: basePlanId,
    offerId: offerId,
    offerToken: 'token-$basePlanId-$offerId',
    hasFreeTrial: hasFreeTrial,
    freeTrialPeriod: hasFreeTrial ? 'P1Y' : null,
    renewalPrice: monthly ? '₹25.00' : '₹199.00',
    renewalPeriod: monthly ? 'P1M' : 'P1Y',
    storeDetails: Object(),
  );
}

StorePurchase _purchase({
  required StorePurchaseStatus status,
  String productId = PremiumConfig.proProductId,
  bool pendingCompletePurchase = false,
  String? errorMessage,
}) {
  return StorePurchase(
    productId: productId,
    status: status,
    purchaseId: 'purchase-id',
    transactionDate: '1',
    serverVerificationData: 'play-token',
    localVerificationData: 'local-data',
    verificationSource: 'google_play',
    pendingCompletePurchase: pendingCompletePurchase,
    errorMessage: errorMessage,
    storeDetails: Object(),
  );
}

class _BusinessFixture extends BusinessController {
  _BusinessFixture(super.store);
  @override
  bool get configured => true;
  @override
  Future<void> refresh({bool catalog = false}) async {}
}

class _FakeBillingClient implements BillingClient {
  _FakeBillingClient({
    this.supported = true,
    this.available = true,
    this.products = const [],
    this.restored = const [],
  });

  final bool supported;
  bool available;
  final List<BillingProduct> products;
  final List<StorePurchase> restored;
  final completed = <StorePurchase>[];
  final purchased = <BillingProduct>[];
  StorePurchase? replaced;
  int restoreCalls = 0;
  final _streamController = StreamController<List<StorePurchase>>.broadcast();

  @override
  bool get isSupported => supported;

  @override
  Stream<List<StorePurchase>> get purchaseStream => _streamController.stream;

  @override
  Future<void> completePurchase(StorePurchase purchase) async {
    completed.add(purchase);
  }

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<bool> purchase(BillingProduct product,
      {StorePurchase? replacing}) async {
    replaced = replacing;
    purchased.add(product);
    return true;
  }

  @override
  Future<List<BillingProduct>> queryProducts(Set<String> productIds) async {
    return products.isEmpty ? [_product()] : products;
  }

  @override
  Future<List<StorePurchase>> restorePurchases() async {
    restoreCalls++;
    return restored;
  }

  void emit(List<StorePurchase> purchases) {
    _streamController.add(purchases);
  }

  Future<void> dispose() => _streamController.close();
}

class _FakeVerifier implements PurchaseVerifier {
  const _FakeVerifier({required this.active, this.definitive = true});

  final bool active;
  final bool definitive;

  @override
  String? get configurationMessage => null;

  @override
  bool get isConfigured => true;

  @override
  Future<PurchaseVerificationResult> verify(StorePurchase purchase) async {
    return PurchaseVerificationResult(
      isValid: active,
      isActive: active,
      isDefinitive: definitive,
      expiresAt: _now.add(const Duration(days: 365)),
      message: active ? null : 'Subscription is not active.',
    );
  }
}

class _SequenceVerifier implements PurchaseVerifier {
  _SequenceVerifier(this.results);

  final List<FutureOr<PurchaseVerificationResult>> results;

  @override
  bool get isConfigured => true;

  @override
  String? get configurationMessage => null;

  @override
  Future<PurchaseVerificationResult> verify(StorePurchase purchase) async =>
      results.removeAt(0);
}

class _MemoryEntitlementStorage implements EntitlementStorage {
  _MemoryEntitlementStorage([this.value]);

  CachedEntitlement? value;

  @override
  Future<void> clear() async => value = null;

  @override
  Future<CachedEntitlement?> load() async => value;

  @override
  Future<void> save(CachedEntitlement entitlement) async => value = entitlement;
}
