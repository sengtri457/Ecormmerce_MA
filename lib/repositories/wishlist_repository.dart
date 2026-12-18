import '../core/network/api_client.dart';
import '../core/network/api_envelope.dart';
import '../models/wishlist_item.dart';

abstract class WishlistRepository {
  Future<PaginationResponse<WishlistItem>> getWishlist({
    int page = 0,
    int size = 20,
  });

  Future<WishlistItem> addToWishlist(int productId);

  Future<void> removeFromWishlist(int productId);

  Future<WishlistCheckResult> checkWishlist(int productId);
}

class RemoteWishlistRepository implements WishlistRepository {
  final ApiClient _apiClient;

  RemoteWishlistRepository(this._apiClient);

  @override
  Future<PaginationResponse<WishlistItem>> getWishlist({
    int page = 0,
    int size = 20,
  }) async {
    final json = await _apiClient.get(
      '/wishlist',
      queryParameters: {'page': page, 'size': size},
    );
    return PaginationResponse<WishlistItem>.fromJson(
      json,
      (item) => WishlistItem.fromJson(Map<String, dynamic>.from(item as Map)),
    );
  }

  @override
  Future<WishlistItem> addToWishlist(int productId) async {
    final json = await _apiClient.post('/wishlist/$productId');
    final envelope = SuccessResponse<WishlistItem>.fromJson(
      json,
      (raw) => WishlistItem.fromJson(Map<String, dynamic>.from(raw as Map)),
    );
    return envelope.payload;
  }

  @override
  Future<void> removeFromWishlist(int productId) async {
    await _apiClient.delete('/wishlist/$productId');
  }

  @override
  Future<WishlistCheckResult> checkWishlist(int productId) async {
    final json = await _apiClient.get('/wishlist/check/$productId');
    final envelope = SuccessResponse<WishlistCheckResult>.fromJson(
      json,
      (raw) =>
          WishlistCheckResult.fromJson(Map<String, dynamic>.from(raw as Map)),
    );
    return envelope.payload;
  }
}
