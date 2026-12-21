import '../core/network/api_client.dart';
import '../core/network/api_envelope.dart';
import '../models/refund_models.dart';

abstract class RefundRepository {
  Future<RefundModel> submitRefundRequest({
    required String orderId,
    required String reason,
    required String idempotencyKey,
    String? customerRefundAccount,
  });

  Future<RefundModel?> getOrderRefund(String orderId);

  Future<PaginationResponse<RefundModel>> getRefunds({
    RefundStatus? status,
    int page = 0,
    int size = 20,
    String sort = 'createdAt,desc',
  });
}

class RemoteRefundRepository implements RefundRepository {
  final ApiClient _apiClient;

  RemoteRefundRepository(this._apiClient);

  @override
  Future<RefundModel> submitRefundRequest({
    required String orderId,
    required String reason,
    required String idempotencyKey,
    String? customerRefundAccount,
  }) async {
    final cleanAccount = _normalizeOptional(customerRefundAccount);
    final json = await _apiClient.post(
      '/orders/$orderId/refund-request',
      headers: {'Idempotency-Key': idempotencyKey},
      data: {
        'reason': reason.trim(),
        'customerRefundAccount': ?cleanAccount,
        'idempotencyKey': idempotencyKey,
      },
    );
    final envelope = SuccessResponse<RefundModel>.fromJson(
      json,
      (raw) => RefundModel.fromJson(Map<String, dynamic>.from(raw as Map)),
    );
    return envelope.payload;
  }

  @override
  Future<RefundModel?> getOrderRefund(String orderId) async {
    try {
      final json = await _apiClient.get('/orders/$orderId/refund-request');
      final envelope = SuccessResponse<RefundModel>.fromJson(
        json,
        (raw) => RefundModel.fromJson(Map<String, dynamic>.from(raw as Map)),
      );
      return envelope.payload;
    } on ApiException catch (e) {
      if (e.isNotFound) return null;
      rethrow;
    }
  }

  @override
  Future<PaginationResponse<RefundModel>> getRefunds({
    RefundStatus? status,
    int page = 0,
    int size = 20,
    String sort = 'createdAt,desc',
  }) async {
    final json = await _apiClient.get(
      '/refunds',
      queryParameters: {
        'status': ?status?.apiValue,
        'page': page,
        'size': size,
        'sort': sort,
      },
    );
    return PaginationResponse<RefundModel>.fromJson(
      json,
      (item) => RefundModel.fromJson(Map<String, dynamic>.from(item as Map)),
    );
  }

  String? _normalizeOptional(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }
}
