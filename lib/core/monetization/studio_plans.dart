import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'billing_controller.dart';
import 'plan_option.dart';
import 'billing_models.dart';
import 'premium_config.dart';
import 'purchase_verifier.dart';

List<BillingProduct> studioChoices(
    List<BillingProduct> catalog, String? paidPlan) {
  final result = <BillingProduct>[];
  for (final monthly in [true, false]) {
    final plan =
        monthly ? PremiumConfig.studioMonthly : PremiumConfig.studioAnnual;
    final previous = monthly
        ? PremiumConfig.monthlyBasePlanId
        : PremiumConfig.annualBasePlanId;
    final offer = monthly ? 'pro-month-10' : 'pro-year-149';
    final candidates = catalog.where((p) =>
        p.id == PremiumConfig.studioProductId &&
        p.basePlanId == plan &&
        !p.hasFreeTrial &&
        p.offerToken?.isNotEmpty == true &&
        p.renewalPeriod == (monthly ? 'P1M' : 'P1Y'));
    final regular = candidates.where((p) => p.offerId == null).firstOrNull;
    if (regular == null) continue;
    final discount = candidates
        .where((p) =>
            paidPlan == previous &&
            p.offerId == offer &&
            p.singleIntroPrice != null &&
            p.renewalPrice == regular.renewalPrice &&
            p.currencyCode == regular.currencyCode)
        .firstOrNull;
    if (discount != null) {
      result.insert(0, discount);
    } else {
      result.add(regular);
    }
  }
  return result;
}

typedef _Options = ({StorePurchase? previous, List<BillingProduct> choices});
final _options = FutureProvider.autoDispose<_Options>((ref) async {
  final store = ref.watch(billingClientProvider);
  final pro = ref.watch(billingControllerProvider.select((s) => s.isPro));
  final receipts = await store.restorePurchases();
  StorePurchase? old;
  String? paid;
  for (final item in receipts) {
    if (item.productId == PremiumConfig.studioProductId) {
      throw StateError('Restore Studio first');
    }
    if (item.productId != PremiumConfig.proProductId) continue;
    if (item.status != StorePurchaseStatus.restored &&
        item.status != StorePurchaseStatus.purchased) {
      throw StateError('Pending');
    }
    final verification = await PlayPurchaseVerifier().verify(item);
    if (!verification.isDefinitive ||
        !verification.isValid ||
        !verification.isActive ||
        verification.expiresAt?.isAfter(DateTime.now()) != true ||
        old != null) {
      throw StateError('Refresh Pro');
    }
    old = item;
    paid = verification.paidProPlan;
  }
  if (pro && old == null) throw StateError('Missing Pro');
  final catalog = await store.queryProducts({PremiumConfig.studioProductId});
  return (previous: old, choices: studioChoices(catalog, paid));
});

class StudioPrice extends StatelessWidget {
  const StudioPrice(this.plan, {super.key});
  final BillingProduct plan;
  @override
  Widget build(BuildContext context) {
    final period =
        plan.basePlanId == PremiumConfig.studioMonthly ? 'month' : 'year';
    final price = plan.singleIntroPrice;
    if (price == null) {
      return Text('${plan.renewalPrice} / $period',
          textAlign: TextAlign.center);
    }
    return Column(children: [
      Text('Pro upgrade · First $period',
          style: Theme.of(context)
              .textTheme
              .labelLarge
              ?.copyWith(color: DefaultTextStyle.of(context).style.color)),
      Wrap(
          spacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(plan.renewalPrice,
                style: const TextStyle(
                    decoration: TextDecoration.lineThrough,
                    decorationThickness: 2)),
            Text('$price today',
                style:
                    const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
          ]),
      Text('Then ${plan.renewalPrice}/$period until cancelled',
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
          textAlign: TextAlign.center),
    ]);
  }
}

Future<void> showStudioPlans(BuildContext context) async {
  if (!PremiumConfig.freeLaunchMode) {
    ProviderScope.containerOf(context, listen: false)
        .read(studioBillingProvider.notifier)
        .clearCheckoutFeedback();
  }
  await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => Consumer(builder: (context, ref, _) {
            final state = PremiumConfig.freeLaunchMode
                ? null
                : ref.watch(studioBillingProvider);
            final busy = state == null ||
                ref.watch(billingControllerProvider
                    .select((s) => s.purchasePending)) ||
                state.isInitializing ||
                state.isRestoring ||
                state.purchasePending ||
                !state.verificationConfigured;
            final options =
                state == null || state.isPro ? null : ref.watch(_options);
            final previous = options?.asData?.value.previous;
            final plans =
                options?.asData?.value.choices ?? const <BillingProduct>[];
            return SafeArea(
                child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                              padding: const EdgeInsets.all(18),
                              decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(18),
                                  gradient: const LinearGradient(colors: [
                                    Color(0xff111c34),
                                    Color(0xff284866)
                                  ])),
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Row(children: [
                                      Icon(Icons.auto_awesome,
                                          color: Color(0xffffd575)),
                                      SizedBox(width: 8),
                                      Flexible(
                                          child: Text('SurveyCam Studio',
                                              style: TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 18)))
                                    ]),
                                    const SizedBox(height: 12),
                                    Text(
                                        plans.any((p) =>
                                                p.singleIntroPrice != null)
                                            ? 'Your Pro upgrade offer'
                                            : 'Show the work from start to finish',
                                        style: const TextStyle(
                                            fontSize: 22,
                                            fontWeight: FontWeight.w800,
                                            color: Color(0xffffd575))),
                                    const SizedBox(height: 6),
                                    const Text(
                                        'Everything in Pro plus photo and video capture with five resizable designs and your logo. Compare Before & After photos, check off tasks and get a client signature in one PDF.',
                                        style: TextStyle(
                                            color: Colors.white, height: 1.4)),
                                  ])),
                          const SizedBox(height: 12),
                          if (state == null)
                            const Text(
                                'Purchases are unavailable in this build. Use Classic for free photos and videos.')
                          else if (state.isPro) ...[
                            const Text(
                                'Studio active. Return to the camera to capture.'),
                            FilledButton(
                                onPressed: () => Navigator.pop(context),
                                child: const Text('Done'))
                          ] else ...[
                            if (state.isInitializing ||
                                state.isRestoring ||
                                options?.isLoading == true)
                              const LinearProgressIndicator(),
                            if (!state.verificationConfigured)
                              const Text(
                                  'Checkout is unavailable in this build.')
                            else if (options?.hasError == true)
                              const Text(
                                  'Could not confirm your current plan. Restore before upgrading.'),
                            if (previous != null &&
                                plans.isNotEmpty &&
                                plans.every((p) => p.singleIntroPrice == null))
                              const Text(
                                  'Standard pricing applies. Free trials do not qualify for the paid Pro discount.',
                                  style:
                                      TextStyle(fontWeight: FontWeight.bold)),
                            if (previous != null)
                              const Text(
                                  'Studio replaces Pro and ends any trial immediately. Pro stops renewing separately. Google Play shows any credit and your next billing date.'),
                            if (plans.isEmpty && options?.hasValue == true)
                              const Text(
                                  'Studio is currently unavailable on this Play account.'),
                            if (plans.isNotEmpty)
                              _StudioCheckout(
                                  plans: plans,
                                  previous: previous,
                                  busy: busy || options?.isLoading == true),
                            if (state.error != null || state.message != null)
                              Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 8),
                                  child: Text(state.error ?? state.message!,
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          color: state.error != null
                                              ? Theme.of(context)
                                                  .colorScheme
                                                  .error
                                              : null))),
                            TextButton(
                                onPressed: state.isRestoring ||
                                        state.isInitializing
                                    ? null
                                    : () async {
                                        await ref
                                            .read(
                                                studioBillingProvider.notifier)
                                            .restore();
                                        if (context.mounted) {
                                          ref.invalidate(_options);
                                        }
                                      },
                                child: const Text('Restore Studio')),
                          ]
                        ])));
          }));
}

class _StudioCheckout extends ConsumerStatefulWidget {
  const _StudioCheckout(
      {required this.plans, required this.previous, required this.busy});
  final List<BillingProduct> plans;
  final StorePurchase? previous;
  final bool busy;
  @override
  ConsumerState<_StudioCheckout> createState() => _StudioCheckoutState();
}

class _StudioCheckoutState extends ConsumerState<_StudioCheckout> {
  String? selection, notice;
  bool checking = false;
  Future<void> buy(BillingProduct choice) async {
    if (checking || widget.busy) return;
    final old = widget.previous?.serverVerificationData;
    setState(() {
      checking = true;
      notice = null;
    });
    try {
      final current = await ref.refresh(_options.future);
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      final confirmed = current.choices
          .where((p) =>
              p.basePlanId == choice.basePlanId &&
              p.offerId == choice.offerId &&
              p.currencyCode == choice.currencyCode &&
              p.renewalPeriod == choice.renewalPeriod &&
              p.renewalPrice == choice.renewalPrice &&
              p.singleIntroPrice == choice.singleIntroPrice)
          .firstOrNull;
      if (confirmed == null ||
          current.previous?.serverVerificationData != old) {
        setState(() => notice =
            'Your plan changed. Review the new price before continuing.');
        return;
      }
      await ref
          .read(studioBillingProvider.notifier)
          .buySelectedPlan(choice: confirmed, replacing: current.previous);
    } catch (_) {
      if (mounted) {
        setState(() =>
            notice = 'Could not confirm your plan. Restore and try again.');
      }
    } finally {
      if (mounted) setState(() => checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected =
        widget.plans.where((p) => p.basePlanId == selection).firstOrNull ??
            widget.plans.first;
    final disabled = checking || widget.busy;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 12),
      for (final plan in widget.plans)
        PlanOption(
            key: Key('studio-plan-${plan.basePlanId}'),
            title: plan.renewalPeriod == 'P1M' ? 'Monthly' : 'Yearly',
            price: StudioPrice(plan),
            selected: plan == selected,
            onSelect: disabled
                ? null
                : () => setState(() {
                      selection = plan.basePlanId;
                      notice = null;
                    })),
      const Text('Auto-renews until cancelled in Google Play.',
          textAlign: TextAlign.center),
      if (notice != null) Text(notice!),
      const SizedBox(height: 10),
      FilledButton(
          key: const Key('studio-checkout'),
          onPressed: disabled ? null : () => buy(selected),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          child: Text(
              checking
                  ? 'Checking price…'
                  : '${widget.previous == null ? 'Subscribe to' : 'Upgrade to'} Studio · ${selected.singleIntroPrice ?? selected.renewalPrice}',
              textAlign: TextAlign.center)),
    ]);
  }
}
