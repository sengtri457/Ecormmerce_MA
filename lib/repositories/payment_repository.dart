import '../core/network/api_client.dart';
import '../core/network/api_envelope.dart';
import '../models/payment_models.dart';

abstract class PaymentRepository {
  Future<KhqrPayment> initiateKhqr({required String orderId, String? currency});

  Future<KhqrPayment> getPaymentStatus(String orderId);

  Future<KhqrPayment> verifyPayment(String orderId);
}

class RemotePaymentRepository implements PaymentRepository {
  final ApiClient _apiClient;

  RemotePaymentRepository(this._apiClient);

  @override
  Future<KhqrPayment> initiateKhqr({
    required String orderId,
    String? currency,
  }) async {
    final trimmed = currency?.trim();
    final cleanCurrency =
        (trimmed != null && trimmed.isNotEmpty) ? trimmed.toUpperCase() : null;

    // Omit currency when not explicitly provided so the backend uses the order's currency.
    final json = await _apiClient.post(
      '/payments/khqr/initiate',
      data: {
        'orderId': orderId,
        'currency': ?cleanCurrency,
      },
    );
    return _parsePayment(json);
  }

  @override
  Future<KhqrPayment> getPaymentStatus(String orderId) async {
    final json = await _apiClient.get('/payments/khqr/status/$orderId');
    return _parsePayment(json);
  }

  @override
  Future<KhqrPayment> verifyPayment(String orderId) async {
    final json = await _apiClient.post('/payments/khqr/verify/$orderId');
    return _parsePayment(json);
  }

  KhqrPayment _parsePayment(Map<String, dynamic> json) {
    final envelope = SuccessResponse<KhqrPayment>.fromJson(
      json,
      (raw) => KhqrPayment.fromJson(Map<String, dynamic>.from(raw as Map)),
    );
    return envelope.payload;
  }
}
