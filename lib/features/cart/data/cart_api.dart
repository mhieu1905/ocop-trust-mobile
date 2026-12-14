import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import 'cart_models.dart';

/// Cart API service wired to `ocop-trust` `/cart` endpoints.
class CartApi {
  CartApi(this._apiClient);

  final ApiClient _apiClient;

  Future<CartModel> getCart() async {
    final response = await _apiClient.get<CartModel>(
      '/cart',
      parser: (raw) => CartModel.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }

  Future<CartModel> addItem({
    required String productVariantId,
    required int quantity,
  }) async {
    final response = await _apiClient.post<CartModel>(
      '/cart/items',
      data: <String, dynamic>{
        'productVariantId': productVariantId,
        'quantity': quantity,
      },
      parser: (raw) => CartModel.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }

  Future<CartModel> updateItemQuantity({
    required String itemId,
    required int quantity,
  }) async {
    final response = await _apiClient.patch<CartModel>(
      '/cart/items/$itemId',
      data: <String, dynamic>{'quantity': quantity},
      parser: (raw) => CartModel.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }

  Future<CartModel> removeItem(String itemId) async {
    final response = await _apiClient.delete<CartModel>(
      '/cart/items/$itemId',
      parser: (raw) => CartModel.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }

  Future<void> clearCart() async {
    await _apiClient.delete<Object?>(
      '/cart/clear',
      parser: (raw) => raw,
    );
  }
}

final cartApiProvider = Provider<CartApi>((ref) {
  return CartApi(ref.watch(apiClientProvider));
});
