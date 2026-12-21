import '../core/network/api_client.dart';
import '../core/network/api_envelope.dart';
import '../models/order_models.dart';

abstract class OrderRepository {
  Future<PaginationResponse<OrderSummary>> getOrders({
    OrderStatus? status,
    String? orderNumber,
    int page = 0,
    int size = 20,
    String sort = 'createdAt,desc',
  });

  Future<OrderDetail> getOrderDetail(String orderId);

  Future<OrderDetail> cancelOrder(String orderId, {String? note});
}

class RemoteOrderRepository implements OrderRepository {
  final ApiClient _apiClient;

  RemoteOrderRepository(this._apiClient);

  @override
  Future<PaginationResponse<OrderSummary>> getOrders({
    OrderStatus? status,
    String? orderNumber,
    int page = 0,
    int size = 20,
    String sort = 'createdAt,desc',
  }) async {
    final cleanOrderNumber = _normalizeOptional(orderNumber);
    final json = await _apiClient.get(
      '/orders',
      queryParameters: {
        'status': ?status?.apiValue,
        'orderNumber': ?cleanOrderNumber,
        'page': page,
        'size': size,
        'sort': sort,
      },
    );
    return PaginationResponse<OrderSummary>.fromJson(
      json,
      (item) => OrderSummary.fromJson(Map<String, dynamic>.from(item as Map)),
    );
  }

  @override
  Future<OrderDetail> getOrderDetail(String orderId) async {
    final json = await _apiClient.get('/orders/$orderId');
    final envelope = SuccessResponse<OrderDetail>.fromJson(
      json,
      (raw) => OrderDetail.fromJson(Map<String, dynamic>.from(raw as Map)),
    );
    return envelope.payload;
  }

  @override
  Future<OrderDetail> cancelOrder(String orderId, {String? note}) async {
    final cleanNote = _normalizeOptional(note);
    final json = await _apiClient.post(
      '/orders/$orderId/cancel',
      data: cleanNote != null ? {'note': cleanNote} : <String, dynamic>{},
    );
    final envelope = SuccessResponse<OrderDetail>.fromJson(
      json,
      (raw) => OrderDetail.fromJson(Map<String, dynamic>.from(raw as Map)),
    );
    return envelope.payload;
  }

  String? _normalizeOptional(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }
}
