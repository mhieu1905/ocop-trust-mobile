import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/api_page.dart';
import '../../../core/network/paginated_list_controller.dart';
import '../../auth/presentation/auth_controller.dart';
import 'order_models.dart';

/// Buyer orders, tracking, reviews, return-requests, and A4 PDF invoice API service.
class OrdersApi {
  OrdersApi(this._apiClient);

  final ApiClient _apiClient;

  Future<ApiPage<OrderModel>> getMyOrders({
    int page = 1,
    int limit = 20,
    String? status,
  }) async {
    final response = await _apiClient.get<List<OrderModel>>(
      '/orders',
      queryParameters: <String, dynamic>{
        'page': page,
        'limit': limit,
        if (status != null && status.isNotEmpty) 'status': status,
      },
      parser: (raw) {
        if (raw is List) {
          return raw
              .whereType<Map<String, dynamic>>()
              .map(OrderModel.fromJson)
              .toList();
        }
        if (raw is Map<String, dynamic> && raw['items'] is List) {
          return (raw['items'] as List)
              .whereType<Map<String, dynamic>>()
              .map(OrderModel.fromJson)
              .toList();
        }
        return const <OrderModel>[];
      },
    );
    return apiPageFromEnvelope(response, page: page, limit: limit);
  }

  Future<({List<ReturnRequestSummaryModel> items, bool hasNextPage})>
      getMyReturnRequests({required int page}) async {
    const pageSize = 20;
    final response = await _apiClient.get<List<ReturnRequestSummaryModel>>(
      '/me/return-requests',
      queryParameters: {'page': page, 'limit': pageSize},
      parser: (raw) => (raw as List)
          .map(
            (item) => ReturnRequestSummaryModel.fromJson(item as Map<String, dynamic>),
          )
          .toList(),
    );
    final pagination = response.pagination;
    return (
      items: response.data,
      hasNextPage: pagination != null &&
          (pagination.hasNextPage || page * pageSize < pagination.total),
    );
  }

  Future<ReturnRequestSummaryModel> getMyReturnRequest(String id) async {
    final response = await _apiClient.get<ReturnRequestSummaryModel>(
      '/me/return-requests/$id',
      parser: (raw) =>
          ReturnRequestSummaryModel.fromJson(raw as Map<String, dynamic>),
    );
    return response.data;
  }

  Future<OrderModel> getOrderDetail(String orderId) async {
    final response = await _apiClient.get<OrderModel>(
      '/orders/$orderId',
      parser: (raw) => OrderModel.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }

  Future<List<ShipmentTrackingEventModel>> getOrderTracking(
    String orderId,
  ) async {
    final response = await _apiClient.get<List<ShipmentTrackingEventModel>>(
      '/orders/$orderId/tracking',
      parser: (raw) {
        if (raw is List) {
          return raw
              .whereType<Map<String, dynamic>>()
              .map(ShipmentTrackingEventModel.fromJson)
              .toList();
        }
        return const <ShipmentTrackingEventModel>[];
      },
    );
    return response.data;
  }

  Future<void> cancelOrder(
    String orderId, {
    required String reason,
    String? bankName,
    String? bankAccountNumber,
    String? bankAccountName,
  }) async {
    await _apiClient.patch<Object?>(
      '/orders/$orderId/cancel',
      data: <String, dynamic>{
        'reason': reason.trim(),
        if (bankName != null && bankName.trim().isNotEmpty)
          'bankName': bankName.trim(),
        if (bankAccountNumber != null && bankAccountNumber.trim().isNotEmpty)
          'bankAccountNumber': bankAccountNumber.trim(),
        if (bankAccountName != null && bankAccountName.trim().isNotEmpty)
          'bankAccountName': bankAccountName.trim(),
      },
      parser: (raw) => raw,
    );
  }

  Future<OrderModel> completeOrder(String orderId) async {
    final response = await _apiClient.patch<OrderModel>(
      '/orders/$orderId/complete',
      parser: (raw) => OrderModel.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }

  Future<void> createReview({
    required String productId,
    required String orderItemId,
    required int rating,
    String? content,
    List<String> mediaIds = const <String>[],
  }) async {
    await _apiClient.post<Object?>(
      '/reviews',
      data: <String, dynamic>{
        'productId': productId,
        'orderItemId': orderItemId,
        'rating': rating,
        if (content != null && content.trim().isNotEmpty)
          'content': content.trim(),
        if (mediaIds.isNotEmpty) 'mediaIds': mediaIds,
      },
      parser: (raw) => raw,
    );
  }

  Future<ReturnRequestSummaryModel> createReturnRequest(
    String orderId, {
    required String requestType,
    required String reason,
    required String description,
    required num requestedAmount,
    List<String> evidenceMediaIds = const <String>[],
    String? bankName,
    String? bankAccountNumber,
    String? bankAccountName,
  }) async {
    final response = await _apiClient.post<ReturnRequestSummaryModel>(
      '/orders/$orderId/return-requests',
      data: <String, dynamic>{
        'requestType': requestType,
        'reason': reason,
        'description': description.trim(),
        'requestedAmount': requestedAmount,
        if (evidenceMediaIds.isNotEmpty) 'evidenceMediaIds': evidenceMediaIds,
        if (bankName != null && bankName.trim().isNotEmpty)
          'bankName': bankName.trim(),
        if (bankAccountNumber != null && bankAccountNumber.trim().isNotEmpty)
          'bankAccountNumber': bankAccountNumber.trim(),
        if (bankAccountName != null && bankAccountName.trim().isNotEmpty)
          'bankAccountName': bankAccountName.trim(),
      },
      parser: (raw) => ReturnRequestSummaryModel.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }

  Future<ReturnRequestSummaryModel> cancelReturnRequest(
    String returnRequestId,
  ) async {
    final response = await _apiClient.post<ReturnRequestSummaryModel>(
      '/return-requests/$returnRequestId/cancel',
      parser: (raw) => ReturnRequestSummaryModel.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }

  Future<ReturnRequestSummaryModel> submitReturnShipment(
    String returnRequestId, {
    required String returnShippingCode,
    String? returnTrackingUrl,
  }) async {
    final response = await _apiClient.patch<ReturnRequestSummaryModel>(
      '/return-requests/$returnRequestId/ship',
      data: <String, dynamic>{
        'returnShippingCode': returnShippingCode.trim(),
        if (returnTrackingUrl != null && returnTrackingUrl.trim().isNotEmpty)
          'returnTrackingUrl': returnTrackingUrl.trim(),
      },
      parser: (raw) => ReturnRequestSummaryModel.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }

  Future<ReturnRequestSummaryModel> escalateReturnRequest(
    String returnRequestId,
  ) async {
    final response = await _apiClient.post<ReturnRequestSummaryModel>(
      '/return-requests/$returnRequestId/escalate',
      parser: (raw) => ReturnRequestSummaryModel.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }

  /// Downloads and validates the buyer A4 PDF invoice from `GET /orders/:id/invoice`.
  Future<SavedInvoiceFileModel> downloadOrderInvoice(
    String orderId, {
    String? orderNo,
  }) async {
    final safeOrderToken = ApiClient.sanitizeSafeFilename(
      orderNo ?? orderId,
      fallback: 'order',
    );
    final downloaded = await _apiClient.downloadBinary(
      '/orders/$orderId/invoice',
      fallbackFilename: 'hoa-don-$safeOrderToken.pdf',
    );

    // Verify magic bytes `%PDF-` to prevent saving non-PDF error bodies.
    if (downloaded.bytes.length < 5 ||
        downloaded.bytes[0] != 0x25 ||
        downloaded.bytes[1] != 0x50 ||
        downloaded.bytes[2] != 0x44 ||
        downloaded.bytes[3] != 0x46 ||
        downloaded.bytes[4] != 0x2D) {
      throw const ApiException(
        message: 'Tệp hóa đơn tải về không đúng định dạng PDF chuẩn.',
        statusCode: 422,
      );
    }

    final sandboxDir = await Directory.systemTemp.createTemp('ocop_invoice_');
    final safeFilename = ApiClient.sanitizeSafeFilename(
      downloaded.filename,
      fallback: 'hoa-don-$safeOrderToken.pdf',
    );
    final resolvedSandboxPrefix =
        '${sandboxDir.resolveSymbolicLinksSync()}${Platform.pathSeparator}';
    final targetFile =
        File('${sandboxDir.path}${Platform.pathSeparator}$safeFilename');
    final resolvedTargetParent =
        '${targetFile.parent.resolveSymbolicLinksSync()}${Platform.pathSeparator}';

    if (!resolvedTargetParent.startsWith(resolvedSandboxPrefix)) {
      throw const ApiException(
        message: 'Đường dẫn lưu tệp không hợp lệ.',
        statusCode: 400,
      );
    }

    await targetFile.writeAsBytes(downloaded.bytes, flush: true);
    return SavedInvoiceFileModel(
      filePath: targetFile.path,
      filename: safeFilename,
      sizeBytes: downloaded.bytes.length,
    );
  }
}

final ordersApiProvider = Provider<OrdersApi>((ref) {
  return OrdersApi(ref.watch(apiClientProvider));
});

/// Fetches buyer orders filtered by optional status.
final myOrdersProvider = AsyncNotifierProvider.autoDispose.family<
    PaginatedListController<OrderModel, String?>,
    PaginatedList<OrderModel>,
    String?>(
  () => PaginatedListController(
    (ref, status) {
      final userId =
          ref.watch(authControllerProvider.select((auth) => auth.user?.id));
      if (userId == null) return null;
      final api = ref.watch(ordersApiProvider);
      return (page) => api.getMyOrders(page: page, status: status);
    },
    (order) => order.id,
  ),
);

/// Fetches full lifecycle order details from `GET /orders/:id`.
final orderDetailProvider =
    FutureProvider.family<OrderModel, String>((ref, orderId) async {
  return ref.watch(ordersApiProvider).getOrderDetail(orderId);
});

/// Fetches ViettelPost shipment tracking timeline from `GET /orders/:id/tracking`.
final orderTrackingProvider =
    FutureProvider.family<List<ShipmentTrackingEventModel>, String>(
  (ref, orderId) async {
    return ref.watch(ordersApiProvider).getOrderTracking(orderId);
  },
);

final myReturnRequestsProvider =
    FutureProvider.autoDispose.family((ref, int page) {
  return ref.watch(ordersApiProvider).getMyReturnRequests(page: page);
});

final myReturnRequestProvider =
    FutureProvider.autoDispose.family((ref, String id) {
  return ref.watch(ordersApiProvider).getMyReturnRequest(id);
});
