import '../core/network/api_client.dart';
import '../core/network/api_envelope.dart';
import '../models/checkout_models.dart';

abstract class CheckoutRepository {
  Future<CheckoutPreview> previewCheckout({
    required String shippingAddressId,
    String? promoCode,
    String? notes,
  });

  Future<CheckoutOrder> placeOrder({
    required String shippingAddressId,
    required String idempotencyKey,
    String? promoCode,
    String? notes,
    String? paymentMethod,
  });
}

class RemoteCheckoutRepository implements CheckoutRepository {
  final ApiClient _apiClient;

  RemoteCheckoutRepository(this._apiClient);

  @override
  Future<CheckoutPreview> previewCheckout({
    required String shippingAddressId,
    String? promoCode,
    String? notes,
  }) async {
    final cleanPromo = _normalizeOptional(promoCode, uppercase: true);
    final cleanNotes = _normalizeOptional(notes);

    final json = await _apiClient.post(
      '/checkout/preview',
      data: {
        'shippingAddressId': shippingAddressId,
        'promoCode': ?cleanPromo,
        'notes': ?cleanNotes,
      },
    );
    final envelope = SuccessResponse<CheckoutPreview>.fromJson(
      json,
      (raw) => CheckoutPreview.fromJson(Map<String, dynamic>.from(raw as Map)),
    );
    return envelope.payload;
  }

  @override
  Future<CheckoutOrder> placeOrder({
    required String shippingAddressId,
    required String idempotencyKey,
    String? promoCode,
    String? notes,
    String? paymentMethod,
  }) async {
    final cleanPromo = _normalizeOptional(promoCode, uppercase: true);
    final cleanNotes = _normalizeOptional(notes);

    final json = await _apiClient.post(
      '/checkout/place-order',
      headers: {'Idempotency-Key': idempotencyKey},
      data: {
        'shippingAddressId': shippingAddressId,
        'idempotencyKey': idempotencyKey,
        'promoCode': ?cleanPromo,
        'notes': ?cleanNotes,
        'paymentMethod': ?paymentMethod,
      },
    );
    final envelope = SuccessResponse<CheckoutOrder>.fromJson(
      json,
      (raw) => CheckoutOrder.fromJson(Map<String, dynamic>.from(raw as Map)),
    );
    return envelope.payload;
  }

  String? _normalizeOptional(String? value, {bool uppercase = false}) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return uppercase ? trimmed.toUpperCase() : trimmed;
  }
}
