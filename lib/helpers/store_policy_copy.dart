import '../models/storefront_models.dart';
import 'currency_helper.dart';

extension StorePolicyCopy on PublicStoreSettings {
  String get shippingSummary {
    // Same rule as the backend's calculateShippingFee.
    if (standardShippingFee <= 0 || freeShippingThreshold <= 0) {
      return 'Free on every order';
    }
    return 'Free over ${freeShippingThreshold.toCurrency()}, '
        'otherwise ${standardShippingFee.toCurrency()}';
  }

  /// The backend's summary counts from payment, but a cash order's refund
  /// window starts at delivery.
  String refundSummaryFor({required bool isCashOnDelivery}) =>
      isCashOnDelivery && refundWindowDays > 0
      ? 'Orders are eligible for a refund request within $refundWindowDays days of delivery.'
      : refundPolicySummary;

  String get refundWindowTitle =>
      refundWindowDays > 0 ? '$refundWindowDays-DAY REFUNDS' : 'REFUND POLICY';
}
