import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import 'checkout_models.dart';

/// Checkout & PayOS status polling API wired to `/orders/*`.
class CheckoutApi {
  CheckoutApi(this._apiClient);

  final ApiClient _apiClient;

  Future<ShippingPreviewResponse> previewShipping({
    required String addressId,
    required String paymentMethod,
    Map<String, String>? shopShippingServices,
    List<String>? cartItemIds,
  }) async {
    final response = await _apiClient.post<ShippingPreviewResponse>(
      '/orders/preview-shipping',
      data: <String, dynamic>{
        'addressId': addressId,
        'paymentMethod': paymentMethod,
        if (shopShippingServices != null && shopShippingServices.isNotEmpty)
          'shopShippingServices': shopShippingServices,
        if (cartItemIds != null && cartItemIds.isNotEmpty)
          'cartItemIds': cartItemIds,
      },
      parser: (raw) => ShippingPreviewResponse.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }

  Future<CheckoutResponseModel> checkout({
    required String addressId,
    required String paymentMethod,
    String? buyerNote,
    String? voucherCode,
    Map<String, String>? shopShippingServices,
    List<String>? cartItemIds,
  }) async {
    final response = await _apiClient.post<CheckoutResponseModel>(
      '/orders/checkout',
      data: <String, dynamic>{
        'addressId': addressId,
        'paymentMethod': paymentMethod,
        if (buyerNote != null && buyerNote.trim().isNotEmpty)
          'buyerNote': buyerNote.trim(),
        if (voucherCode != null && voucherCode.trim().isNotEmpty)
          'voucherCode': voucherCode.trim().toUpperCase(),
        if (shopShippingServices != null && shopShippingServices.isNotEmpty)
          'shopShippingServices': shopShippingServices,
        if (cartItemIds != null && cartItemIds.isNotEmpty)
          'cartItemIds': cartItemIds,
      },
      parser: (raw) => CheckoutResponseModel.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }

  Future<CheckoutOrderSummary> getOrderStatus(String orderId) async {
    final response = await _apiClient.get<CheckoutOrderSummary>(
      '/orders/$orderId',
      parser: (raw) => CheckoutOrderSummary.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }
}

final checkoutApiProvider = Provider<CheckoutApi>((ref) {
  return CheckoutApi(ref.watch(apiClientProvider));
});
