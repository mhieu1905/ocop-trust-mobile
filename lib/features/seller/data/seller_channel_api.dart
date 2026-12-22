import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../catalog/data/catalog_models.dart';
import '../../orders/data/order_models.dart';

class SellerProduct {
  SellerProduct.fromJson(Map<String, dynamic> json)
      : product = ProductModel.fromJson(json),
        status = json['status'] as String,
        reviewNote = json['reviewNote'] as String?,
        certificateUrl = json['ocopCertificateUrl'] as String?;

  final ProductModel product;
  final String status;
  final String? reviewNote;
  final String? certificateUrl;

  bool get canEdit => status == 'DRAFT' || status == 'REJECTED';
}

class SellerBatch {
  SellerBatch.fromJson(Map<String, dynamic> json)
      : id = json['id'] as String,
        code = json['batchCode'] as String,
        isRevoked = json['blockchainStatus'] == 'REVOKED';

  final String id;
  final String code;
  final bool isRevoked;
}

typedef SellerPageRequest = ({int page, String? status});
typedef SellerPage<T> = ({List<T> items, bool hasNext, int? total});

class SellerChannelApi {
  SellerChannelApi(this._client);

  final ApiClient _client;
  static const _pageSize = 20;

  Future<SellerPage<T>> _list<T>(
    String path,
    SellerPageRequest request,
    T Function(Map<String, dynamic>) parse,
  ) async {
    final response = await _client.get(
      path,
      queryParameters: {
        'page': request.page,
        'limit': _pageSize,
        if (request.status != null) 'status': request.status,
      },
      parser: (raw) =>
          (raw as List).cast<Map<String, dynamic>>().map(parse).toList(),
    );
    final total = response.pagination?.total;
    return (
      items: response.data,
      total: total,
      hasNext: total != null
          ? request.page * _pageSize < total
          : response.data.length == _pageSize,
    );
  }

  Future<SellerPage<SellerProduct>> products(SellerPageRequest request) =>
      _list('/seller/products', request, SellerProduct.fromJson);

  Future<SellerProduct> product(String id) async {
    final response = await _client.get(
      '/seller/products/$id',
      parser: (raw) => SellerProduct.fromJson(raw as Map<String, dynamic>),
    );
    return response.data;
  }

  Future<String> saveProduct(String? id, Map<String, Object?> payload) async {
    if (id == null) {
      final response = await _client.post(
        '/seller/products',
        data: payload,
        parser: (raw) => (raw as Map<String, dynamic>)['id'] as String,
      );
      return response.data;
    }
    await _client.patch(
      '/seller/products/$id',
      data: payload,
      parser: (raw) => raw,
    );
    return id;
  }

  Future<void> submitProduct(String id) async {
    await _client.post('/seller/products/$id/submit', parser: (raw) => raw);
  }

  Future<SellerPage<OrderModel>> orders(SellerPageRequest request) =>
      _list('/seller/orders', request, OrderModel.fromJson);

  Future<OrderModel> order(String id) async {
    final response = await _client.get(
      '/seller/orders/$id',
      parser: (raw) => OrderModel.fromJson(raw as Map<String, dynamic>),
    );
    return response.data;
  }

  Future<List<SellerBatch>> batches(String productId) async {
    final response = await _client.get(
      '/seller/products/$productId/batches',
      parser: (raw) => (raw as List)
          .cast<Map<String, dynamic>>()
          .map(SellerBatch.fromJson)
          .where((batch) => !batch.isRevoked)
          .toList(),
    );
    return response.data;
  }

  Future<void> updateOrder(
    String id,
    String status, {
    String? reason,
    Map<String, String> batches = const {},
  }) async {
    await _client.patch(
      '/seller/orders/$id/status',
      data: {
        'status': status,
        if (reason != null) 'cancelledReason': reason,
        if (batches.isNotEmpty)
          'itemBatches': [
            for (final entry in batches.entries)
              {'orderItemId': entry.key, 'batchId': entry.value},
          ],
      },
      parser: (raw) => raw,
    );
  }
}

final sellerChannelApiProvider = Provider<SellerChannelApi>((ref) {
  ref.watch(authControllerProvider.select((state) => state.user?.id));
  return SellerChannelApi(ref.watch(apiClientProvider));
});

final sellerProductsProvider = FutureProvider.autoDispose
    .family<SellerPage<SellerProduct>, SellerPageRequest>(
  (ref, request) => ref.watch(sellerChannelApiProvider).products(request),
);

final sellerProductProvider =
    FutureProvider.autoDispose.family<SellerProduct, String>(
  (ref, id) => ref.watch(sellerChannelApiProvider).product(id),
);

final sellerOrdersProvider = FutureProvider.autoDispose
    .family<SellerPage<OrderModel>, SellerPageRequest>(
  (ref, request) => ref.watch(sellerChannelApiProvider).orders(request),
);

final sellerOrderProvider =
    FutureProvider.autoDispose.family<OrderModel, String>(
  (ref, id) => ref.watch(sellerChannelApiProvider).order(id),
);

final sellerBatchesProvider =
    FutureProvider.autoDispose.family<List<SellerBatch>, String>(
  (ref, id) => ref.watch(sellerChannelApiProvider).batches(id),
);
