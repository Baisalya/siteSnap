import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'billing_controller.dart';
import 'business.dart';
import 'business_screen.dart';
import 'studio_plans.dart';
import 'plan_option.dart';
import 'billing_models.dart';
import 'premium_config.dart';

Future<void> showProUpgrade(BuildContext context) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute(builder: (_) => const ProUpgradeScreen()),
  );
}

class ProUpgradeScreen extends StatefulWidget {
  const ProUpgradeScreen(
      {super.key, this.billingOverride, this.business = false});
  final BillingState? billingOverride;
  final bool business;

  @override
  State<ProUpgradeScreen> createState() => _PremiumState();
}

class _PremiumState extends State<ProUpgradeScreen> {
  late bool business = widget.business;
  @override
  Widget build(BuildContext context) {
    const gold = Color(0xffffd574);
    return Theme(
        data: ThemeData.dark(useMaterial3: true).copyWith(
            scaffoldBackgroundColor: const Color(0xff07111f),
            colorScheme: const ColorScheme.dark(
                primary: gold,
                onPrimary: Color(0xff07111f),
                surface: Color(0xff101f32))),
        child: Scaffold(
            appBar: AppBar(
                title: const Text('SurveyCam Premium',
                    style:
                        TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                backgroundColor: Colors.transparent),
            body: SafeArea(
                top: false,
                child: Column(children: [
                  Container(
                      margin: const EdgeInsets.fromLTRB(18, 0, 18, 8),
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                          color: const Color(0xff17273b),
                          borderRadius: BorderRadius.circular(16)),
                      child: Row(children: [
                        for (final team in [false, true])
                          Expanded(
                              child: Semantics(
                                  selected: business == team,
                                  child: TextButton.icon(
                                      style: TextButton.styleFrom(
                                          backgroundColor: business == team
                                              ? gold
                                              : Colors.transparent,
                                          foregroundColor: business == team
                                              ? const Color(0xff101f32)
                                              : Colors.white70,
                                          minimumSize: const Size(0, 44),
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 4),
                                          shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(12))),
                                      onPressed: () =>
                                          setState(() => business = team),
                                      icon: Icon(team ? Icons.groups_rounded : Icons.person_rounded,
                                          size: 19),
                                      label: Text(team ? 'Business' : 'Personal',
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w700))))),
                      ])),
                  Expanded(
                      child: business
                          ? BusinessScreen(
                              embedded: true,
                              onManage: _PersonalPlans._openPlaySubscriptions)
                          : _PersonalPlans(
                              billingOverride: widget.billingOverride))
                ]))));
  }
}

class _PersonalPlans extends ConsumerWidget {
  const _PersonalPlans({this.billingOverride});

  /// Allows deterministic previews and widget tests without connecting to
  /// Google Play. Production callers leave this null.
  final BillingState? billingOverride;

  static final Uri _manageSubscriptionUri = Uri.parse(
    'https://play.google.com/store/account/subscriptions'
    '?package=com.baishalya.surveycam',
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final BillingState billing =
        billingOverride ?? ref.watch(proMembershipBillingProvider);
    final canInteract =
        billingOverride == null && !PremiumConfig.freeLaunchMode;
    final product = billing.product;
    final hasTrial = product?.hasFreeTrial == true;
    final isLaunchOffer =
        hasTrial && product?.offerId == PremiumConfig.launchOfferId;
    final trialLabel = _trialLabel(product?.freeTrialPeriod);
    final studioPending = canInteract &&
        ref.watch(studioBillingProvider.select((s) => s.purchasePending));
    final busy = studioPending ||
        billing.isInitializing ||
        billing.isRestoring ||
        billing.purchasePending;
    final canSubscribe = !PremiumConfig.freeLaunchMode &&
        billing.storeAvailable &&
        billing.verificationConfigured &&
        product != null &&
        !busy &&
        !billing.isPro;

    final studio =
        canInteract && ref.watch(studioBillingProvider.select((s) => s.isPro));
    final team =
        canInteract && ref.watch(businessProvider.select((s) => s.active));
    final includedByTeam = team && !billing.isPro;
    final primary = _PrimaryAction(
      billing: billing,
      product: product,
      busy: busy,
      canSubscribe: canSubscribe,
      trialLabel: trialLabel,
      onSubscribe: canInteract
          ? () => ref.read(billingControllerProvider.notifier).buyPro()
          : _noAction,
      onManage: _openPlaySubscriptions,
    );
    return ListView(
      key: PageStorageKey(('personal-plans', team, studio, billing.isPro)),
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
      children: [
        if (team)
          const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: Text(
                  'Your team includes Pro and Studio. No additional purchase is needed. Existing personal plans renew separately.',
                  style: TextStyle(color: Color(0xff74e7c1)))),
        if (!studio && !includedByTeam)
          Row(children: [
            const Expanded(
                child: Text('SurveyCam Pro',
                    style:
                        TextStyle(fontWeight: FontWeight.w800, fontSize: 17))),
            const SizedBox(width: 8),
            Flexible(
                child: Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                        onPressed: billing.purchasePending
                            ? null
                            : () => showStudioPlans(context),
                        icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                        label: const Text('See Studio'))))
          ]),
        if (studio || includedByTeam)
          const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.verified_rounded, color: Color(0xff74e7c1)),
              title: Text('Studio active'),
              subtitle: Text(
                  'Use Templates to brand photos and videos. In Gallery, select photos and open PDF for Before & After, a checklist and client sign-off.'))
        else
          _OfferHero(
            billing: billing,
            product: product,
            isLaunchOffer: isLaunchOffer,
            trialLabel: trialLabel,
          ),
        const SizedBox(height: 18),
        if (!billing.isPro &&
            !team &&
            !PremiumConfig.freeLaunchMode &&
            billing.plans.isNotEmpty) ...[
          _PlanSelector(
            plans: billing.plans,
            selected: product,
            onSelect: busy || !canInteract
                ? null
                : (id) =>
                    ref.read(billingControllerProvider.notifier).selectPlan(id),
          ),
          const SizedBox(height: 14),
        ],
        if (billing.isPro)
          _MembershipDetails(
            studio: studio,
            billing: billing,
            // Store catalog options are not the account's purchased plan.
            product: billingOverride == null || billing.plans.length > 1
                ? null
                : product,
          )
        else if (!PremiumConfig.freeLaunchMode &&
            !team &&
            (product != null || billing.isInitializing || billing.isRestoring))
          _PriceSummary(
            product: product,
            hasTrial: hasTrial,
            trialLabel: trialLabel,
          ),
        if (!billing.isPro && !team && !PremiumConfig.freeLaunchMode) ...[
          const SizedBox(height: 12),
          primary
        ],
        if (!PremiumConfig.freeLaunchMode &&
            !includedByTeam &&
            !billing.isInitializing &&
            !billing.isRestoring &&
            (billing.error != null ||
                !billing.verificationConfigured ||
                billing.message != null))
          Padding(
              padding: const EdgeInsets.only(top: 10),
              child: _StatusCard(
                  isError:
                      billing.error != null || !billing.verificationConfigured,
                  message: billing.error ??
                      (!billing.verificationConfigured
                          ? 'Payments unavailable. Please update SurveyCam.'
                          : billing.message!))),
        if (!studio && !team)
          Card(
              margin: const EdgeInsets.symmetric(vertical: 14),
              color: const Color(0xff122339),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  leading: const Icon(Icons.auto_awesome_rounded,
                      color: Color(0xffffd574)),
                  title: Text(
                      billing.isPro ? 'Upgrade to Studio' : 'SurveyCam Studio',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Everything in Pro, plus'),
                            const SizedBox(height: 6),
                            const Text(
                                '• Capture with 5 designs, your logo and custom sizing\n• Before & After photo reports\n• Site checklists and client sign-off',
                                style: TextStyle(
                                    color: Colors.white, height: 1.5)),
                            const SizedBox(height: 8),
                            Text(
                                billing.isPro
                                    ? 'Check upgrade price'
                                    : 'View Studio plans',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xffffd574))),
                          ])),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: billing.purchasePending
                      ? null
                      : () => showStudioPlans(context))),
        if (studio) const SizedBox(height: 16),
        Text(
          billing.isPro || team ? 'Your Pro benefits' : 'Included in Pro',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          billing.isPro || team
              ? 'Organize site visits and share a PDF with your client.'
              : 'Capture for free with Classic in black or white. Preview all five designs for free. Choose Studio or Business to use them in photos and videos.',
          style: const TextStyle(
            color: Color(0xFFAAB7C8),
            fontSize: 13,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 14),
        const _BenefitGrid(),
        const SizedBox(height: 22),
        if (billing.isPro || PremiumConfig.freeLaunchMode) primary,
        if (!PremiumConfig.freeLaunchMode) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            key: const Key('pro-restore-button'),
            onPressed: billing.isRestoring ||
                    billing.isInitializing ||
                    !canInteract
                ? null
                : () async {
                    await Future.wait([
                      ref.read(billingControllerProvider.notifier).restore(),
                      ref.read(studioBillingProvider.notifier).restore()
                    ]);
                  },
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              foregroundColor: Colors.white,
              side: const BorderSide(color: Color(0xFF31445D)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
            ),
            icon: const Icon(Icons.restore_rounded, size: 19),
            label: Text(billing.isPro ? 'Refresh status' : 'Restore purchase'),
          ),
        ],
        const SizedBox(height: 8),
        TextButton(
          onPressed: _openPlaySubscriptions,
          child: const Text('Manage or cancel in Google Play'),
        ),
        const SizedBox(height: 4),
        if (!includedByTeam)
          _LegalCopy(product: billing.isPro ? null : product),
      ],
    );
  }

  static Future<void> _openPlaySubscriptions() async {
    await launchUrl(
      _manageSubscriptionUri,
      mode: LaunchMode.externalApplication,
    );
  }

  static Future<void> _noAction() async {}
}

class _OfferHero extends StatelessWidget {
  const _OfferHero({
    required this.billing,
    required this.product,
    required this.isLaunchOffer,
    required this.trialLabel,
  });

  final BillingState billing;
  final BillingProduct? product;
  final bool isLaunchOffer;
  final String trialLabel;

  @override
  Widget build(BuildContext context) {
    final launchDeadline =
        isLaunchOffer ? PremiumConfig.launchOfferEndsAt : null;
    final title = switch ((
      billing.isPro,
      PremiumConfig.freeLaunchMode,
      isLaunchOffer,
      billing.isInitializing || billing.isRestoring,
    )) {
      (true, _, _, _) => 'Your Pro plan is active',
      (_, true, _, _) => 'Pro is included\nduring free launch',
      (_, _, _, true) => 'Checking your\nPro status',
      (_, _, true, _) => '$trialLabel free',
      _ => 'Turn site photos into PDF reports',
    };
    final subtitle = billing.isPro
        ? 'Thank you for supporting SurveyCam.'
        : PremiumConfig.freeLaunchMode
            ? 'Try every prepared Pro feature before paid access is switched on.'
            : isLaunchOffer
                ? 'Get project folders, reusable notes and signed PDF reports. Pay nothing today.'
                : 'Group photos by project, reuse field notes and send a signed report from your phone.';

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF5A35D6), Color(0xFF1267C8), Color(0xFF0A9B92)],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF3979E8).withValues(alpha: 0.24),
            blurRadius: 28,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -34,
            top: -38,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.09),
              ),
            ),
          ),
          Positioned(
            right: 36,
            bottom: -52,
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.black.withValues(alpha: 0.09),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.24),
                        ),
                      ),
                      child: const Icon(
                        Icons.workspace_premium_rounded,
                        color: Color(0xFFFFDC73),
                        size: 27,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: _HeroBadge(
                          label: billing.isPro
                              ? 'ACTIVE'
                              : isLaunchOffer
                                  ? 'FREE TRIAL'
                                  : 'SURVEYCAM PRO',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    height: 1.04,
                    letterSpacing: -0.9,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.84),
                    fontSize: 13.5,
                    height: 1.45,
                  ),
                ),
                if (launchDeadline != null && !billing.isPro) ...[
                  const SizedBox(height: 18),
                  _LaunchDeadline(deadline: launchDeadline),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroBadge extends StatelessWidget {
  const _HeroBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFF07111F).withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 9.5,
          letterSpacing: 0.8,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _LaunchDeadline extends StatelessWidget {
  const _LaunchDeadline({required this.deadline});

  final DateTime deadline;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final remainingDays = deadline.difference(now).inDays.clamp(0, 9999) + 1;
    final text = now.isBefore(deadline)
        ? 'Join by ${_shortDate(deadline)}  •  $remainingDays days left'
        : 'Google Play confirms current offer availability';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0xFF07111F).withValues(alpha: 0.24),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.schedule_rounded, color: Colors.white, size: 16),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              text,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PriceSummary extends StatelessWidget {
  const _PriceSummary({
    required this.product,
    required this.hasTrial,
    required this.trialLabel,
  });

  final BillingProduct? product;
  final bool hasTrial;
  final String trialLabel;

  @override
  Widget build(BuildContext context) {
    final loading = product == null;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF101D2D),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF233851)),
      ),
      child: loading
          ? const Row(
              children: [
                SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Loading Google Play price…',
                    style: TextStyle(color: Color(0xFFAAB7C8)),
                  ),
                ),
              ],
            )
          : Text(
              hasTrial
                  ? 'Free for $trialLabel. Then ${product!.renewalPrice} ${_renewalLabel(product!.renewalPeriod)} until cancelled.'
                  : 'Renews at ${product!.renewalPrice} ${_renewalLabel(product!.renewalPeriod)} until cancelled in Google Play.',
              style: const TextStyle(
                  color: Color(0xFFCBD6E6), fontSize: 13, height: 1.35)),
    );
  }
}

class _PlanSelector extends StatelessWidget {
  const _PlanSelector({
    required this.plans,
    required this.selected,
    required this.onSelect,
  });

  final List<BillingProduct> plans;
  final BillingProduct? selected;
  final ValueChanged<String>? onSelect;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Choose a Pro plan',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        for (final plan in plans)
          PlanOption(
            key: Key('pro-plan-${plan.basePlanId}'),
            selected: selected?.basePlanId == plan.basePlanId,
            title: plan.renewalPeriod == 'P1M' ? 'Monthly' : 'Yearly',
            price: Text(plan.renewalPrice),
            detail: plan.hasFreeTrial
                ? '${_trialLabel(plan.freeTrialPeriod)} free, then ${plan.renewalPrice} ${_renewalLabel(plan.renewalPeriod)}'
                : 'No free trial · Renews ${plan.renewalPeriod == 'P1M' ? 'monthly' : 'yearly'}',
            onSelect:
                onSelect == null ? null : () => onSelect!(plan.basePlanId!),
          ),
      ],
    );
  }
}

class _MembershipDetails extends StatelessWidget {
  final bool studio;
  const _MembershipDetails({
    required this.studio,
    required this.billing,
    required this.product,
  });

  final BillingState billing;
  final BillingProduct? product;

  @override
  Widget build(BuildContext context) {
    final expiresAt = billing.entitlementExpiresAt?.toLocal();
    final verification = switch (billing.entitlementSource) {
      EntitlementSource.playStore => (
          'Google Play verified',
          'Your purchase was checked securely with Google Play.',
        ),
      EntitlementSource.cached => (
          'Protected offline access',
          'Using your most recently verified membership.',
        ),
      EntitlementSource.none => (
          'Membership active',
          'Subscription details are managed securely by Google Play.',
        ),
    };
    final billingDetail = product == null
        ? 'Pricing and renewal are managed in Google Play.'
        : '${product!.renewalPrice} ${_renewalLabel(product!.renewalPeriod)}';

    return Container(
      key: const Key('pro-membership-details'),
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: const Color(0xFF101D2D),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFF31577B)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1E8B70).withValues(alpha: 0.12),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: const Color(0xFF43D5A3).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.verified_rounded,
                  color: Color(0xFF65E0B8),
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Membership details',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      studio
                          ? 'SurveyCam Studio account'
                          : 'SurveyCam Pro account',
                      style: const TextStyle(
                        color: Color(0xFF8FA3BA),
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                key: const Key('pro-membership-status'),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF43D5A3).withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(
                    color: const Color(0xFF43D5A3).withValues(alpha: 0.34),
                  ),
                ),
                child: const Text(
                  'ACTIVE',
                  style: TextStyle(
                    color: Color(0xFF74E7C1),
                    fontSize: 9.5,
                    letterSpacing: 0.8,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _MembershipRow(
            icon: Icons.workspace_premium_outlined,
            label: 'Plan',
            value: studio
                ? 'SurveyCam Studio'
                : _planLabel(product?.renewalPeriod),
            detail: billingDetail,
          ),
          const _MembershipDivider(),
          _MembershipRow(
            icon: Icons.security_rounded,
            label: 'Verification',
            value: verification.$1,
            detail: verification.$2,
          ),
          const _MembershipDivider(),
          _MembershipRow(
            icon: Icons.event_available_rounded,
            label: expiresAt == null ? 'Access' : 'Current period',
            value: expiresAt == null
                ? 'Active on this account'
                : 'Active through ${_shortDate(expiresAt)}',
            detail: 'Google Play controls renewal and cancellation.',
          ),
        ],
      ),
    );
  }
}

class _MembershipDivider extends StatelessWidget {
  const _MembershipDivider();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 13),
      child: Divider(height: 1, color: Color(0xFF253B52)),
    );
  }
}

class _MembershipRow extends StatelessWidget {
  const _MembershipRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.detail,
  });

  final IconData icon;
  final String label;
  final String value;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: const Color(0xFF72A7FF), size: 20),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label.toUpperCase(),
                style: const TextStyle(
                  color: Color(0xFF73879E),
                  fontSize: 9,
                  letterSpacing: 0.8,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                detail,
                style: const TextStyle(
                  color: Color(0xFF8FA3BA),
                  fontSize: 10.5,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BenefitGrid extends StatelessWidget {
  const _BenefitGrid();

  static const _benefits = [
    (
      Icons.palette_rounded,
      'Pro overlay colors',
      'Brand-ready color choices',
    ),
    (
      Icons.folder_copy_rounded,
      'Project folders',
      'Keep every site organized',
    ),
    (
      Icons.picture_as_pdf_rounded,
      'PDF proof reports',
      'Add a stamp or signature',
    ),
    (
      Icons.branding_watermark_rounded,
      'Classic branding',
      'Your logo and title on Classic',
    ),
    (
      Icons.note_alt_rounded,
      'Full note history',
      'Search notes and save favourites',
    ),
    (
      Icons.verified_user_rounded,
      'Proof verification',
      'Tamper-evident proof IDs',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final twoColumns = constraints.maxWidth >= 330;
        final width =
            twoColumns ? (constraints.maxWidth - 10) / 2 : constraints.maxWidth;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: _benefits
              .map(
                (benefit) => SizedBox(
                  width: width,
                  child: _Benefit(
                    icon: benefit.$1,
                    title: benefit.$2,
                    detail: benefit.$3,
                  ),
                ),
              )
              .toList(growable: false),
        );
      },
    );
  }
}

class _Benefit extends StatelessWidget {
  const _Benefit({
    required this.icon,
    required this.title,
    required this.detail,
  });

  final IconData icon;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 104),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFF101D2D),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFF1D3148)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: const Color(0xFF72A7FF), size: 22),
          const SizedBox(height: 10),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            detail,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFF8799AE),
              fontSize: 10.5,
              height: 1.25,
            ),
          ),
        ],
      ),
    );
  }
}

class _PrimaryAction extends StatelessWidget {
  const _PrimaryAction({
    required this.billing,
    required this.product,
    required this.busy,
    required this.canSubscribe,
    required this.trialLabel,
    required this.onSubscribe,
    required this.onManage,
  });

  final BillingState billing;
  final BillingProduct? product;
  final bool busy;
  final bool canSubscribe;
  final String trialLabel;
  final Future<void> Function() onSubscribe;
  final Future<void> Function() onManage;

  @override
  Widget build(BuildContext context) {
    final label = billing.isPro
        ? 'Manage subscription'
        : PremiumConfig.freeLaunchMode
            ? 'Pro included during free launch'
            : billing.isInitializing || billing.isRestoring
                ? 'Checking subscription…'
                : billing.purchasePending
                    ? 'Waiting for Google Play…'
                    : product?.hasFreeTrial == true
                        ? 'Start $trialLabel free trial'
                        : product == null
                            ? 'Pro currently unavailable'
                            : 'Subscribe for ${product!.displayPrice} ${_renewalLabel(product!.renewalPeriod)}';
    final onPressed = billing.isPro
        ? onManage
        : PremiumConfig.freeLaunchMode
            ? () async => Navigator.of(context).maybePop()
            : canSubscribe
                ? onSubscribe
                : null;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(17),
        gradient: const LinearGradient(
          colors: [Color(0xFF6E55F7), Color(0xFF2B8DED)],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF4B7DFF).withValues(alpha: 0.25),
            blurRadius: 20,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      child: FilledButton.icon(
        key: const Key('pro-primary-cta'),
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(56),
          backgroundColor: Colors.transparent,
          disabledBackgroundColor: const Color(0xFF26374A),
          foregroundColor: Colors.white,
          disabledForegroundColor: const Color(0xFF8290A0),
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(17),
          ),
        ),
        icon: busy && !PremiumConfig.freeLaunchMode
            ? const SizedBox.square(
                dimension: 19,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Icon(
                billing.isPro
                    ? Icons.manage_accounts_rounded
                    : Icons.workspace_premium_rounded,
              ),
        label: Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.message, this.isError = false});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final color = isError ? const Color(0xFFFF7E8A) : const Color(0xFF72A7FF);
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        border: Border.all(color: color.withValues(alpha: 0.3)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isError ? Icons.info_outline_rounded : Icons.check_circle_outline,
            color: color,
            size: 19,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: color, height: 1.35, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _LegalCopy extends StatelessWidget {
  const _LegalCopy({required this.product});

  final BillingProduct? product;

  @override
  Widget build(BuildContext context) {
    final trial = product?.hasFreeTrial == true
        ? '${_trialLabel(product!.freeTrialPeriod)} free for eligible new subscribers, then ${product!.renewalPrice} ${_renewalLabel(product!.renewalPeriod)}. '
        : product == null
            ? ''
            : '${product!.displayPrice} charged when you subscribe, then ${product!.renewalPrice} ${_renewalLabel(product!.renewalPeriod)}. ';
    return Text(
      'Payment and eligibility are confirmed by Google Play. $trial'
      'The subscription renews automatically unless cancelled in Google Play before renewal. You keep access until the paid or trial period ends.',
      textAlign: TextAlign.center,
      style: const TextStyle(
        color: Color(0xFF687A8F),
        fontSize: 10.5,
        height: 1.45,
      ),
    );
  }
}

String _trialLabel(String? isoPeriod) {
  final match = RegExp(r'^P(\d+)([DMY])$').firstMatch(isoPeriod ?? '');
  if (match == null) return 'limited-time';
  final amount = int.tryParse(match.group(1)!) ?? 1;
  final unit = switch (match.group(2)) {
    'D' => amount == 1 ? 'day' : 'days',
    'M' => amount == 1 ? 'month' : 'months',
    'Y' => amount == 1 ? 'year' : 'years',
    _ => 'period',
  };
  return '$amount $unit';
}

String _renewalLabel(String? isoPeriod) {
  if (isoPeriod == 'P1M') return 'per month';
  if (isoPeriod == 'P1Y') return 'per year';
  final period = _trialLabel(isoPeriod);
  return period == 'limited-time' ? 'per billing period' : 'every $period';
}

String _planLabel(String? isoPeriod) {
  return switch (isoPeriod) {
    'P1Y' => 'SurveyCam Pro · Annual',
    'P1M' => 'SurveyCam Pro · Monthly',
    _ => 'SurveyCam Pro',
  };
}

String _shortDate(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}
