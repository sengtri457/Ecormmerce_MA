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

  String get refundWindowTitle =>
      refundWindowDays > 0 ? '$refundWindowDays-DAY REFUNDS' : 'REFUND POLICY';
}
