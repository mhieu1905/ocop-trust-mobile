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
    T Function(Map<String, dynamic>) parse, {
    Map<String, Object?> filters = const {},
  }) async {
    final response = await _client.get(
      path,
      queryParameters: {
        'page': request.page,
        'limit': _pageSize,
        if (request.status != null) 'status': request.status,
        ...filters,
      },
      parser: (raw) {
        final items = raw is Map<String, dynamic> ? raw['items'] : raw;
        return (
          items:
              (items as List).cast<Map<String, dynamic>>().map(parse).toList(),
          total: raw is Map<String, dynamic>
              ? (raw['total'] as num?)?.toInt()
              : null,
        );
      },
    );
    final total = response.data.total ?? response.pagination?.total;
    return (
      items: response.data.items,
      total: total,
      hasNext: total != null
          ? request.page * _pageSize < total
          : response.data.items.length == _pageSize,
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

  Future<SellerRecord> _record(
    String path, {
    Map<String, Object?>? query,
  }) async {
    final response = await _client.get(
      path,
      queryParameters: query,
      parser: (raw) => raw as SellerRecord,
    );
    return response.data;
  }

  Future<SellerRecord> overview() {
    final now = DateTime.now().toUtc();
    return _record(
      '/seller/analytics/overview',
      query: {
        'fromDate': now.subtract(const Duration(days: 7)).toIso8601String(),
        'toDate': now.toIso8601String(),
      },
    );
  }

  Future<SellerRecord> inventoryAlerts() => _record('/seller/inventory-alerts');

  Future<SellerRecord> shop() => _record('/seller/my-shop');

  Future<void> updateShop({
    required String name,
    required String description,
    String? logoMediaId,
    String? coverMediaId,
  }) async {
    await _client.patch(
      '/seller/my-shop',
      data: {
        'name': name,
        'description': description,
        if (logoMediaId != null) 'logoMediaId': logoMediaId,
        if (coverMediaId != null) 'coverMediaId': coverMediaId,
      },
      parser: (raw) => raw,
    );
  }

  Future<SellerPage<SellerRecord>> operations(SellerOperationRequest request) =>
      _list(
        request.kind.path,
        (page: request.page, status: request.status),
        (item) => item,
        filters: {
          if (request.kind == SellerOperation.reviews && request.unreplied)
            'unrepliedOnly': true,
        },
      );

  Future<SellerRecord> operation(SellerOperation kind, String id) =>
      _record('${kind.path}/$id');

  Future<void> replyToReview(String id, String reply) async {
    await _client.patch(
      '/seller/reviews/$id/reply',
      data: {'reply': reply},
      parser: (raw) => raw,
    );
  }

  Future<void> respondToReturn(String id, String action, String note) async {
    await _client.patch(
      '/seller/return-requests/$id/respond',
      data: {
        'action': action,
        if (note.isNotEmpty) 'sellerNote': note,
      },
      parser: (raw) => raw,
    );
  }

  Future<void> confirmReturnReceived(String id) async {
    await _client.patch(
      '/seller/return-requests/$id/confirm-received',
      parser: (raw) => raw,
    );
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

typedef SellerRecord = Map<String, dynamic>;

enum SellerOperation {
  reviews('/seller/reviews'),
  returns('/seller/return-requests'),
  payouts('/seller/payouts');

  const SellerOperation(this.path);
  final String path;
}

typedef SellerOperationRequest = ({
  SellerOperation kind,
  int page,
  String? status,
  bool unreplied,
});

final sellerOverviewProvider = FutureProvider.autoDispose(
  (ref) => ref.watch(sellerChannelApiProvider).overview(),
);

final sellerInventoryProvider = FutureProvider.autoDispose(
  (ref) => ref.watch(sellerChannelApiProvider).inventoryAlerts(),
);

final sellerShopProvider = FutureProvider.autoDispose(
  (ref) => ref.watch(sellerChannelApiProvider).shop(),
);

final sellerOperationsProvider = FutureProvider.autoDispose
    .family<SellerPage<SellerRecord>, SellerOperationRequest>(
  (ref, request) => ref.watch(sellerChannelApiProvider).operations(request),
);

final sellerOperationProvider =
    FutureProvider.autoDispose.family<SellerRecord, (SellerOperation, String)>(
  (ref, request) =>
      ref.watch(sellerChannelApiProvider).operation(request.$1, request.$2),
);
