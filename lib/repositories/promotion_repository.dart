import '../core/network/api_client.dart';
import '../core/network/api_envelope.dart';
import '../models/promotion_validation.dart';

abstract class PromotionRepository {
  Future<PromotionValidation> validatePromotion({
    required String code,
    required double subtotal,
  });
}

class RemotePromotionRepository implements PromotionRepository {
  final ApiClient _apiClient;

  RemotePromotionRepository(this._apiClient);

  @override
  Future<PromotionValidation> validatePromotion({
    required String code,
    required double subtotal,
  }) async {
    final json = await _apiClient.post(
      '/promotions/validate',
      data: {
        'code': code.trim().toUpperCase(),
        'subtotal': subtotal,
      },
    );
    final envelope = SuccessResponse<PromotionValidation>.fromJson(
      json,
      (raw) => PromotionValidation.fromJson(
        Map<String, dynamic>.from(raw as Map),
      ),
    );
    return envelope.payload;
  }
}
