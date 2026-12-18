import '../core/network/api_client.dart';
import '../core/network/api_envelope.dart';
import '../models/cart_item.dart';

abstract class CartRepository {
  Future<CartModel> getCurrentCart();

  Future<CartModel> addItem({required String variantId, required int quantity});

  Future<CartModel> updateItem(
    String cartItemId, {
    int? quantity,
    bool? selected,
  });

  Future<CartModel> selectAll(bool selected);

  Future<CartModel> moveItemToWishlist(String cartItemId);

  Future<CartModel> removeItem(String cartItemId);

  Future<void> clearCart();
}

class RemoteCartRepository implements CartRepository {
  final ApiClient _apiClient;

  RemoteCartRepository(this._apiClient);

  @override
  Future<CartModel> getCurrentCart() async {
    final json = await _apiClient.get('/cart');
    return _parseCart(json);
  }

  @override
  Future<CartModel> addItem({
    required String variantId,
    required int quantity,
  }) async {
    final json = await _apiClient.post(
      '/cart/items',
      data: {'variantId': variantId, 'quantity': quantity},
    );
    return _parseCart(json);
  }

  @override
  Future<CartModel> updateItem(
    String cartItemId, {
    int? quantity,
    bool? selected,
  }) async {
    final body = <String, dynamic>{
      'quantity': ?quantity,
      'selected': ?selected,
    };
    final json = await _apiClient.put('/cart/items/$cartItemId', data: body);
    return _parseCart(json);
  }

  @override
  Future<CartModel> selectAll(bool selected) async {
    final json = await _apiClient.patch(
      '/cart/select-all',
      queryParameters: {'selected': selected},
    );
    return _parseCart(json);
  }

  @override
  Future<CartModel> moveItemToWishlist(String cartItemId) async {
    final json = await _apiClient.post(
      '/cart/items/$cartItemId/move-to-wishlist',
    );
    return _parseCart(json);
  }

  @override
  Future<CartModel> removeItem(String cartItemId) async {
    final json = await _apiClient.delete('/cart/items/$cartItemId');
    return _parseCart(json);
  }

  @override
  Future<void> clearCart() async {
    await _apiClient.delete('/cart');
  }

  CartModel _parseCart(Map<String, dynamic> json) {
    final envelope = SuccessResponse<CartModel>.fromJson(
      json,
      (raw) => CartModel.fromJson(Map<String, dynamic>.from(raw as Map)),
    );
    return envelope.payload;
  }
}
