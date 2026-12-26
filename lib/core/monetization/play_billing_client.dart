import 'dart:io';

import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import 'package:in_app_purchase_android/billing_client_wrappers.dart'
    show ReplacementMode, RecurrenceMode, PricingPhaseWrapper;
import 'billing_client.dart';
import 'billing_models.dart';
import 'premium_config.dart';

String? studioIntroPrice(List<PricingPhaseWrapper> phases) {
  if (phases.length != 2) return null;
  final intro = phases.first;
  final renewal = phases.last;
  if (renewal.recurrenceMode != RecurrenceMode.infiniteRecurring ||
      !(intro.recurrenceMode == RecurrenceMode.nonRecurring ||
          (intro.recurrenceMode == RecurrenceMode.finiteRecurring &&
              intro.billingCycleCount == 1)) ||
      !(intro.billingPeriod == renewal.billingPeriod ||
          (intro.billingPeriod == 'P12M' && renewal.billingPeriod == 'P1Y')) ||
      intro.priceCurrencyCode != renewal.priceCurrencyCode ||
      intro.priceAmountMicros <= 0 ||
      intro.priceAmountMicros >= renewal.priceAmountMicros) {
    return null;
  }
  return intro.formattedPrice;
}

class PlayBillingClient implements BillingClient {
  PlayBillingClient({InAppPurchase? store})
      : _store = store ?? InAppPurchase.instance;

  final InAppPurchase _store;
  Future<List<StorePurchase>>? _inFlightRestore;

  @override
  bool get isSupported => Platform.isAndroid;

  @override
  Stream<List<StorePurchase>> get purchaseStream =>
      _store.purchaseStream.map(_mapPurchases);

  @override
  Future<bool> isAvailable() => _store.isAvailable();

  @override
  Future<List<BillingProduct>> queryProducts(Set<String> productIds) async {
    final response = await _store.queryProductDetails(productIds);
    if (response.error != null) {
      throw StateError(response.error!.message);
    }
    return response.productDetails.map(_mapProduct).toList(growable: false);
  }

  @override
  Future<bool> purchase(BillingProduct product,
      {StorePurchase? replacing}) async {
    final details = product.storeDetails;
    if (details is! ProductDetails) {
      throw ArgumentError('Product details are not from Google Play.');
    }

    // Prevent an independent Pro renewal if Studio was bought on another
    // device, or a previous entitlement refresh has not completed yet.
    if (product.id == PremiumConfig.proProductId && Platform.isAndroid) {
      final inventory = await restorePurchases();
      if (inventory.any((p) => p.productId == PremiumConfig.studioProductId)) {
        throw StateError('Studio includes Pro. Restore Studio to continue.');
      }
    }
    final previous = replacing?.storeDetails;
    if (replacing != null &&
        (details is! GooglePlayProductDetails ||
            previous is! GooglePlayPurchaseDetails)) {
      throw StateError('Could not identify the plan being replaced.');
    }
    final PurchaseParam purchaseParam;
    if (details is GooglePlayProductDetails) {
      purchaseParam = GooglePlayPurchaseParam(
        productDetails: details,
        changeSubscriptionParam: previous is GooglePlayPurchaseDetails
            ? ChangeSubscriptionParam(
                oldPurchaseDetails: previous,
                replacementMode: ReplacementMode.chargeFullPrice)
            : null,
        offerToken: product.offerToken ?? details.offerToken,
      );
    } else {
      purchaseParam = PurchaseParam(productDetails: details);
    }
    return _store.buyNonConsumable(purchaseParam: purchaseParam);
  }

  @override
  // Play returns the complete account inventory. Share concurrent refreshes
  // between Pro and Studio without retaining a stale result after completion.
  Future<List<StorePurchase>> restorePurchases() =>
      _inFlightRestore ??= _queryPurchases().whenComplete(() {
        _inFlightRestore = null;
      });

  Future<List<StorePurchase>> _queryPurchases() async {
    if (!Platform.isAndroid) {
      await _store.restorePurchases();
      return const [];
    }

    final addition =
        _store.getPlatformAddition<InAppPurchaseAndroidPlatformAddition>();
    final response = await addition.queryPastPurchases();
    if (response.error != null) {
      throw StateError(response.error!.message);
    }
    return _mapPurchases(response.pastPurchases);
  }

  @override
  Future<void> completePurchase(StorePurchase purchase) async {
    final details = purchase.storeDetails;
    if (details is! PurchaseDetails) {
      throw ArgumentError('Purchase details are not from Google Play.');
    }
    await _store.completePurchase(details);
  }

  BillingProduct _mapProduct(ProductDetails details) {
    if (details is! GooglePlayProductDetails ||
        details.subscriptionIndex == null) {
      return BillingProduct(
        id: details.id,
        title: details.title,
        description: details.description,
        displayPrice: details.price,
        currencyCode: details.currencyCode,
        basePlanId: null,
        offerId: null,
        offerToken: null,
        hasFreeTrial: false,
        freeTrialPeriod: null,
        renewalPrice: details.price,
        renewalPeriod: null,
        storeDetails: details,
      );
    }

    final offer = details
        .productDetails.subscriptionOfferDetails![details.subscriptionIndex!];
    final phases = offer.pricingPhases;
    final introPrice = studioIntroPrice(phases);
    final freePhase =
        phases.where((phase) => phase.priceAmountMicros == 0).firstOrNull;
    final renewalPhase =
        phases.where((phase) => phase.priceAmountMicros > 0).lastOrNull;

    return BillingProduct(
      id: details.id,
      title: details.title,
      description: details.description,
      displayPrice: details.price,
      currencyCode: details.currencyCode,
      basePlanId: offer.basePlanId,
      offerId: offer.offerId,
      offerToken: offer.offerIdToken,
      hasFreeTrial: freePhase != null,
      freeTrialPeriod: freePhase?.billingPeriod,
      renewalPrice: renewalPhase?.formattedPrice ?? details.price,
      renewalPeriod: renewalPhase?.billingPeriod,
      singleIntroPrice: introPrice,
      introDiscountPercent: introPrice == null
          ? null
          : ((phases.last.priceAmountMicros - phases.first.priceAmountMicros) *
                  100 /
                  phases.last.priceAmountMicros)
              .round(),
      storeDetails: details,
    );
  }

  static List<StorePurchase> _mapPurchases(
    List<PurchaseDetails> purchases,
  ) {
    return purchases.map(_mapPurchase).toList(growable: false);
  }

  static StorePurchase _mapPurchase(PurchaseDetails details) {
    return StorePurchase(
      productId: details.productID,
      status: switch (details.status) {
        PurchaseStatus.pending => StorePurchaseStatus.pending,
        PurchaseStatus.purchased => StorePurchaseStatus.purchased,
        PurchaseStatus.restored => StorePurchaseStatus.restored,
        PurchaseStatus.canceled => StorePurchaseStatus.canceled,
        PurchaseStatus.error => StorePurchaseStatus.error,
      },
      purchaseId: details.purchaseID,
      transactionDate: details.transactionDate,
      serverVerificationData: details.verificationData.serverVerificationData,
      localVerificationData: details.verificationData.localVerificationData,
      verificationSource: details.verificationData.source,
      pendingCompletePurchase: details.pendingCompletePurchase,
      errorMessage: details.error?.message,
      storeDetails: details,
    );
  }
}
