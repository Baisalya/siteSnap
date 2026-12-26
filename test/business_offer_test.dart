import 'package:flutter_test/flutter_test.dart';
import 'package:surveycam/core/monetization/billing_models.dart';
import 'package:surveycam/core/monetization/business.dart';

void main() {
  test('Only eligible yearly plans use the first-year offer token', () {
    BillingProduct team({String? offer, bool annual = true, int? discount}) =>
        BillingProduct(
            id: 'surveycam_business_5',
            title: 'Business',
            description: '',
            displayPrice: '',
            currencyCode: 'INR',
            basePlanId: annual ? 'annual' : 'monthly',
            offerId: offer,
            offerToken: offer ?? 'regular',
            hasFreeTrial: false,
            freeTrialPeriod: null,
            renewalPrice: annual ? 'INR 1,999' : 'INR 199',
            renewalPeriod: annual ? 'P1Y' : 'P1M',
            singleIntroPrice: discount == null ? null : 'INR 1,399',
            introDiscountPercent: discount,
            storeDetails: 1);
    final yearly = team();
    final monthly = team(annual: false);
    const id = 'business-first-year';
    final promo = team(offer: id, discount: 30);
    expect(businessCatalog([promo]), isEmpty);
    expect(businessCatalog([monthly, yearly, promo]), [monthly, promo]);
    expect(
        businessCatalog([
          monthly,
          yearly,
          team(offer: id),
          team(offer: 'unknown', discount: 30),
          team(offer: id, annual: false, discount: 30)
        ]),
        [monthly, yearly]);
  });
}
