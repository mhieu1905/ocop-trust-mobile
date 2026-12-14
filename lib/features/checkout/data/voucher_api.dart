import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import 'voucher_models.dart';

/// Voucher discovery and live discount preview API service.
class VoucherApi {
  VoucherApi(this._apiClient);

  final ApiClient _apiClient;

  Future<List<VoucherModel>> getAvailableVouchers({String? shopId}) async {
    final response = await _apiClient.get<List<VoucherModel>>(
      '/vouchers/available',
      queryParameters: <String, dynamic>{
        if (shopId != null && shopId.isNotEmpty) 'shopId': shopId,
      },
      parser: (raw) {
        if (raw is List) {
          return raw
              .whereType<Map<String, dynamic>>()
              .map(VoucherModel.fromJson)
              .toList();
        }
        if (raw is Map<String, dynamic> && raw['items'] is List) {
          return (raw['items'] as List)
              .whereType<Map<String, dynamic>>()
              .map(VoucherModel.fromJson)
              .toList();
        }
        return const <VoucherModel>[];
      },
    );
    return response.data;
  }

  /// Collects active platform vouchers plus shop-specific vouchers for all shops in cart.
  Future<List<VoucherModel>> getAvailableVouchersForShops(
    List<String> shopIds,
  ) async {
    final uniqueShops = shopIds.where((id) => id.isNotEmpty).toSet().toList();
    if (uniqueShops.isEmpty) {
      return getAvailableVouchers();
    }

    final seenIds = <String>{};
    final merged = <VoucherModel>[];
    for (final shopId in uniqueShops) {
      final list = await getAvailableVouchers(shopId: shopId);
      for (final v in list) {
        if (seenIds.add(v.id.isNotEmpty ? v.id : v.code)) {
          merged.add(v);
        }
      }
    }
    return merged;
  }

  Future<VoucherPreviewResultModel> previewVoucher({
    required String code,
    required String shopId,
    required num subtotal,
    required num shippingFee,
  }) async {
    final response = await _apiClient.post<VoucherPreviewResultModel>(
      '/vouchers/preview',
      data: <String, dynamic>{
        'code': code.trim().toUpperCase(),
        'shopId': shopId,
        'subtotal': subtotal,
        'shippingFee': shippingFee,
      },
      parser: (raw) => VoucherPreviewResultModel.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }
}

final voucherApiProvider = Provider<VoucherApi>((ref) {
  return VoucherApi(ref.watch(apiClientProvider));
});
