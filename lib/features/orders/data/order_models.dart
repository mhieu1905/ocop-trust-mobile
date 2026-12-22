import '../../checkout/data/checkout_models.dart';

/// Single line item inside an order matching `OrderItemResponseDto`.
class OrderItemModel {
  const OrderItemModel({
    required this.id,
    required this.productId,
    required this.productVariantId,
    required this.productName,
    required this.variantTitle,
    required this.price,
    required this.quantity,
    required this.totalPrice,
    this.sku,
    this.originProvince,
    this.isReviewed = false,
    this.reviewId,
    this.traceabilityHashSnapshot,
    this.ocopStarLevel,
    this.isPreOrderSnapshot = false,
    this.preOrderLeadDaysSnapshot,
    this.productBatchId,
    this.batchCodeSnapshot,
    this.batchHashSnapshot,
    this.batchQrCodeUrl,
  });

  final String id;
  final String productId;
  final String productVariantId;
  final String productName;
  final String variantTitle;
  final String? sku;
  final String? originProvince;
  final num price;
  final int quantity;
  final num totalPrice;
  final bool isReviewed;
  final String? reviewId;
  final String? traceabilityHashSnapshot;
  final int? ocopStarLevel;
  final bool isPreOrderSnapshot;
  final int? preOrderLeadDaysSnapshot;
  final String? productBatchId;
  final String? batchCodeSnapshot;
  final String? batchHashSnapshot;
  final String? batchQrCodeUrl;

  bool get hasBatchTraceability =>
      batchHashSnapshot != null && batchHashSnapshot!.trim().isNotEmpty;

  bool get hasProductTraceability =>
      traceabilityHashSnapshot != null &&
      traceabilityHashSnapshot!.trim().isNotEmpty;

  factory OrderItemModel.fromJson(Map<String, dynamic> json) {
    return OrderItemModel(
      id: json['id']?.toString() ?? '',
      productId: json['productId']?.toString() ?? '',
      productVariantId: json['productVariantId']?.toString() ?? '',
      productName: json['productName']?.toString() ?? '',
      variantTitle: json['variantTitle']?.toString() ?? '',
      sku: json['sku']?.toString(),
      originProvince: json['originProvince']?.toString(),
      price: (json['price'] as num?) ?? num.tryParse('${json['price']}') ?? 0,
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      totalPrice: (json['totalPrice'] as num?) ??
          num.tryParse('${json['totalPrice']}') ??
          0,
      isReviewed: json['isReviewed'] as bool? ?? false,
      reviewId: json['reviewId']?.toString(),
      traceabilityHashSnapshot: json['traceabilityHashSnapshot']?.toString(),
      ocopStarLevel: (json['ocopStarLevel'] as num?)?.toInt(),
      isPreOrderSnapshot: json['isPreOrderSnapshot'] as bool? ?? false,
      preOrderLeadDaysSnapshot:
          (json['preOrderLeadDaysSnapshot'] as num?)?.toInt(),
      productBatchId: json['productBatchId']?.toString(),
      batchCodeSnapshot: json['batchCodeSnapshot']?.toString(),
      batchHashSnapshot: json['batchHashSnapshot']?.toString(),
      batchQrCodeUrl: json['batchQrCodeUrl']?.toString(),
    );
  }
}

/// Full return / refund / dispute lifecycle model matching `ReturnRequestResponseDto`.
class ReturnRequestSummaryModel {
  const ReturnRequestSummaryModel({
    required this.id,
    required this.status,
    required this.requestType,
    required this.reason,
    this.orderId,
    this.orderNo,
    this.description,
    this.evidenceUrls = const <String>[],
    this.requestedAmount = 0,
    this.refundAmount,
    this.sellerNote,
    this.sellerRespondedAt,
    this.adminNote,
    this.adminDecision,
    this.resolvedAt,
    this.bankName,
    this.bankAccountNumber,
    this.bankAccountName,
    this.returnShippingCode,
    this.returnTrackingUrl,
    this.createdAt,
  });

  final String id;
  final String? orderId;
  final String? orderNo;
  final String status;
  final String requestType;
  final String reason;
  final String? description;
  final List<String> evidenceUrls;
  final num requestedAmount;
  final num? refundAmount;
  final String? sellerNote;
  final DateTime? sellerRespondedAt;
  final String? adminNote;
  final String? adminDecision;
  final DateTime? resolvedAt;
  final String? bankName;
  final String? bankAccountNumber;
  final String? bankAccountName;
  final String? returnShippingCode;
  final String? returnTrackingUrl;
  final DateTime? createdAt;

  bool get canCancel => status == 'PENDING';
  bool get canSubmitShipment => status == 'WAITING_RETURN';
  bool get canEscalate => status == 'REJECTED';

  /// Matches `OrderService.completeMyOrder` blocking logic.
  bool get isBlockingCompletion {
    switch (status) {
      case 'PENDING':
      case 'WAITING_RETURN':
      case 'RETURN_SHIPPED':
      case 'DISPUTED':
      case 'ACCEPTED':
        return true;
      case 'RESOLVED_BY_ADMIN':
        return adminDecision == 'REFUND_BUYER';
      default:
        return false;
    }
  }

  String get statusLabel {
    switch (status) {
      case 'PENDING':
        return 'Chờ Shop phản hồi';
      case 'WAITING_RETURN':
        return 'Chờ gửi trả hàng';
      case 'RETURN_SHIPPED':
        return 'Đang gửi hàng trả về';
      case 'ACCEPTED':
        return 'Đã duyệt hoàn tiền';
      case 'REJECTED':
        return 'Shop từ chối';
      case 'DISPUTED':
        return 'Chờ Sàn phân xử';
      case 'RESOLVED_BY_ADMIN':
        return adminDecision == 'REFUND_BUYER'
            ? 'Sàn phán quyết: Hoàn tiền'
            : 'Sàn phán quyết: Bác khiếu nại';
      case 'CANCELLED':
        return 'Đã rút khiếu nại';
      default:
        return status;
    }
  }

  String get requestTypeLabel => requestType == 'RETURN_AND_REFUND'
      ? 'Trả hàng & Hoàn tiền'
      : 'Hoàn tiền không trả hàng';

  String get reasonLabel {
    switch (reason) {
      case 'DAMAGED_PRODUCT':
        return 'Sản phẩm hư hỏng / dập nát';
      case 'WRONG_PRODUCT':
        return 'Giao sai sản phẩm';
      case 'EXPIRED_OR_POOR_QUALITY':
        return 'Hết hạn / chất lượng kém';
      case 'MISSING_ITEMS':
        return 'Thiếu số lượng hàng';
      case 'COUNTERFEIT_OCOP':
        return 'Nghi ngờ hàng giả / sai nguồn gốc OCOP';
      case 'OTHER':
        return 'Lý do khác';
      default:
        return reason;
    }
  }

  factory ReturnRequestSummaryModel.fromJson(Map<String, dynamic> json) {
    final rawEvidence = json['evidenceUrls'];
    final order = json['order'];
    return ReturnRequestSummaryModel(
      id: json['id']?.toString() ?? '',
      orderId: json['orderId']?.toString(),
      orderNo:
          order is Map<String, dynamic> ? order['orderNo']?.toString() : null,
      status: json['status']?.toString() ?? 'PENDING',
      requestType:
          (json['requestType'] ?? json['type'])?.toString() ?? 'REFUND_ONLY',
      reason: json['reason']?.toString() ?? '',
      description: json['description']?.toString(),
      evidenceUrls: rawEvidence is List
          ? rawEvidence
              .map((e) => e.toString())
              .where((e) => e.trim().isNotEmpty)
              .toList()
          : const <String>[],
      requestedAmount: num.tryParse('${json['requestedAmount']}') ?? 0,
      refundAmount: num.tryParse('${json['refundAmount']}'),
      sellerNote:
          (json['sellerNote'] ?? json['sellerRejectReason'])?.toString(),
      sellerRespondedAt: json['sellerRespondedAt'] != null
          ? DateTime.tryParse(json['sellerRespondedAt'].toString())
          : null,
      adminNote: (json['adminNote'] ?? json['adminNotes'])?.toString(),
      adminDecision: json['adminDecision']?.toString(),
      resolvedAt: json['resolvedAt'] != null
          ? DateTime.tryParse(json['resolvedAt'].toString())
          : null,
      bankName: json['bankName']?.toString(),
      bankAccountNumber: json['bankAccountNumber']?.toString(),
      bankAccountName: json['bankAccountName']?.toString(),
      returnShippingCode: json['returnShippingCode']?.toString(),
      returnTrackingUrl: json['returnTrackingUrl']?.toString(),
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
    );
  }
}

/// Delivery recipient snapshot stored inside `OrderResponseDto.shippingAddressSnapshot`.
class OrderAddressSnapshotModel {
  const OrderAddressSnapshotModel({
    required this.recipientName,
    required this.phone,
    required this.fullAddress,
  });

  final String recipientName;
  final String phone;
  final String fullAddress;

  factory OrderAddressSnapshotModel.fromJson(Map<String, dynamic> json) {
    final fallbackAddress = <String>[
      json['street']?.toString() ?? '',
      json['ward']?.toString() ?? '',
      json['district']?.toString() ?? '',
      json['province']?.toString() ?? '',
    ].where((s) => s.trim().isNotEmpty).join(', ');

    return OrderAddressSnapshotModel(
      recipientName: json['recipientName']?.toString() ?? '',
      phone: json['phone']?.toString() ?? '',
      fullAddress: json['fullAddress']?.toString().isNotEmpty == true
          ? json['fullAddress'].toString()
          : fallbackAddress,
    );
  }
}

/// Inline PayOS VietQR payment snapshot stored on unpaid `PAYOS` orders.
class OrderPayOsResumeInfoModel {
  const OrderPayOsResumeInfoModel({
    this.qrCode,
    this.qrImageUrl,
    this.bin,
    this.accountNumber,
    this.accountName,
    this.amount,
    this.description,
  });

  final String? qrCode;
  final String? qrImageUrl;
  final String? bin;
  final String? accountNumber;
  final String? accountName;
  final num? amount;
  final String? description;

  factory OrderPayOsResumeInfoModel.fromJson(Map<String, dynamic> json) {
    return OrderPayOsResumeInfoModel(
      qrCode: json['qrCode']?.toString(),
      qrImageUrl: json['qrImageUrl']?.toString(),
      bin: json['bin']?.toString(),
      accountNumber: json['accountNumber']?.toString(),
      accountName: json['accountName']?.toString(),
      amount: json['amount'] != null
          ? (json['amount'] as num?) ?? num.tryParse('${json['amount']}')
          : null,
      description: json['description']?.toString(),
    );
  }
}

/// Shipment tracking checkpoint from `GET /orders/:id/tracking`.
class ShipmentTrackingEventModel {
  const ShipmentTrackingEventModel({
    required this.id,
    required this.carrier,
    required this.trackingNo,
    required this.statusCode,
    this.statusName,
    this.note,
    this.locationName,
    this.employeeName,
    this.employeePhone,
    this.eventAt,
  });

  final String id;
  final String carrier;
  final String trackingNo;
  final int statusCode;
  final String? statusName;
  final String? note;
  final String? locationName;
  final String? employeeName;
  final String? employeePhone;
  final DateTime? eventAt;

  factory ShipmentTrackingEventModel.fromJson(Map<String, dynamic> json) {
    return ShipmentTrackingEventModel(
      id: json['id']?.toString() ?? '',
      carrier: json['carrier']?.toString() ?? 'VIETTELPOST',
      trackingNo: json['trackingNo']?.toString() ?? '',
      statusCode: (json['statusCode'] as num?)?.toInt() ?? 0,
      statusName: json['statusName']?.toString(),
      note: json['note']?.toString(),
      locationName: json['locationName']?.toString(),
      employeeName: json['employeeName']?.toString(),
      employeePhone: json['employeePhone']?.toString(),
      eventAt: json['eventAt'] != null
          ? DateTime.tryParse(json['eventAt'].toString())
          : (json['createdAt'] != null
              ? DateTime.tryParse(json['createdAt'].toString())
              : null),
    );
  }
}

/// Verified locally saved PDF invoice metadata.
class SavedInvoiceFileModel {
  const SavedInvoiceFileModel({
    required this.filePath,
    required this.filename,
    required this.sizeBytes,
  });

  final String filePath;
  final String filename;
  final int sizeBytes;
}

/// Buyer order model matching `OrderResponseDto`.
class OrderModel {
  const OrderModel({
    required this.id,
    required this.orderNo,
    required this.shopId,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.orderStatus,
    required this.subtotal,
    required this.shippingFee,
    required this.totalAmount,
    required this.items,
    required this.createdAt,
    this.checkoutSessionId,
    this.shopName,
    this.shippingAddressSnapshot,
    this.voucherCode,
    this.voucherScope,
    this.productDiscountAmount = 0,
    this.shippingDiscountAmount = 0,
    this.shippingOrderCode,
    this.shippingServiceCode,
    this.shippingTrackingUrl,
    this.payOsCheckoutUrl,
    this.payOsExpiresAt,
    this.payOsPaymentInfo,
    this.buyerNote,
    this.cancelledReason,
    this.cancelledAt,
    this.bankName,
    this.bankAccountNumber,
    this.bankAccountName,
    this.deliveredAt,
    this.completedAt,
    this.isPreOrder = false,
    this.preOrderLeadDays,
    this.expectedShipDate,
    this.returnRequest,
  });

  final String id;
  final String orderNo;
  final String? checkoutSessionId;
  final String shopId;
  final String? shopName;
  final OrderAddressSnapshotModel? shippingAddressSnapshot;
  final String paymentMethod;
  final String paymentStatus;
  final String orderStatus;
  final num subtotal;
  final num shippingFee;
  final num totalAmount;
  final String? voucherCode;
  final String? voucherScope;
  final num productDiscountAmount;
  final num shippingDiscountAmount;
  final String? shippingOrderCode;
  final String? shippingServiceCode;
  final String? shippingTrackingUrl;
  final String? payOsCheckoutUrl;
  final DateTime? payOsExpiresAt;
  final OrderPayOsResumeInfoModel? payOsPaymentInfo;
  final String? buyerNote;
  final String? cancelledReason;
  final DateTime? cancelledAt;
  final String? bankName;
  final String? bankAccountNumber;
  final String? bankAccountName;
  final DateTime createdAt;
  final DateTime? deliveredAt;
  final DateTime? completedAt;
  final bool isPreOrder;
  final int? preOrderLeadDays;
  final String? expectedShipDate;
  final ReturnRequestSummaryModel? returnRequest;
  final List<OrderItemModel> items;

  bool get canCancel =>
      orderStatus == 'PENDING' || orderStatus == 'CONFIRMED';

  bool get isDelivered => orderStatus == 'DELIVERED';
  bool get isCompleted => orderStatus == 'COMPLETED';
  bool get isCancelled => orderStatus == 'CANCELLED';
  String? get cancelledReasonLabel {
    final reason = cancelledReason?.trim();
    if (reason == 'Auto-cancelled due to payment expiration (PayOS)') {
      return 'Đơn hàng tự động bị hủy do hết thời hạn thanh toán qua PayOS.';
    }
    return reason?.isNotEmpty == true ? reason : null;
  }

  bool get isPaid => paymentStatus == 'PAID';

  bool get canConfirmReceipt =>
      isDelivered && (returnRequest == null || !returnRequest!.isBlockingCompletion);

  bool get canCreateReturnRequest {
    if (!isDelivered ||
        (returnRequest != null && returnRequest!.status != 'CANCELLED')) {
      return false;
    }
    final deliveryTime = deliveredAt;
    return deliveryTime == null ||
        !DateTime.now().isAfter(deliveryTime.add(const Duration(hours: 48)));
  }

  bool get canReviewItems => isCompleted || isDelivered;

  bool get canDownloadInvoice => !isCancelled;

  bool get canResumePayOs {
    if (paymentMethod.toUpperCase() != 'PAYOS' ||
        paymentStatus.toUpperCase() != 'PENDING' ||
        orderStatus.toUpperCase() != 'PENDING') {
      return false;
    }
    final hasResumePayload = payOsPaymentInfo != null ||
        (payOsCheckoutUrl != null && payOsCheckoutUrl!.isNotEmpty);
    if (!hasResumePayload) {
      return false;
    }
    if (payOsExpiresAt != null && DateTime.now().isAfter(payOsExpiresAt!)) {
      return false;
    }
    return true;
  }

  /// Converts this order into a `CheckoutResponseModel` for seamless VietQR resume.
  CheckoutResponseModel toPayOsCheckoutModel() {
    final info = payOsPaymentInfo;
    return CheckoutResponseModel(
      checkoutSessionId: checkoutSessionId ?? id,
      totalAmount: info?.amount ?? totalAmount,
      paymentMethod: 'PAYOS',
      paymentUrl: payOsCheckoutUrl,
      qrCode: info?.qrCode,
      qrImageUrl: info?.qrImageUrl,
      paymentInfo: info != null
          ? PayOsPaymentInfoModel(
              amount: info.amount ?? totalAmount,
              bin: info.bin,
              accountNumber: info.accountNumber,
              accountName: info.accountName,
              description: info.description,
            )
          : null,
      orders: <CheckoutOrderSummary>[
        CheckoutOrderSummary(
          id: id,
          orderNo: orderNo,
          orderStatus: orderStatus,
          paymentStatus: paymentStatus,
          totalAmount: totalAmount,
          shopName: shopName,
          payOsExpiresAt: payOsExpiresAt,
        ),
      ],
    );
  }

  String get statusLabel {
    switch (orderStatus) {
      case 'PENDING':
        return 'Chờ xác nhận';
      case 'CONFIRMED':
        return 'Đã xác nhận';
      case 'PROCESSING':
        return 'Chờ lấy hàng';
      case 'SHIPPED':
        return 'Đang giao hàng';
      case 'DELIVERED':
        return 'Đã giao hàng';
      case 'COMPLETED':
        return 'Hoàn thành';
      case 'CANCELLED':
        return 'Đã hủy';
      default:
        return orderStatus;
    }
  }

  String get paymentStatusLabel {
    switch (paymentStatus) {
      case 'PAID':
        return 'Đã thanh toán';
      case 'PENDING':
        return 'Chờ thanh toán';
      case 'REFUND_PENDING':
        return 'Đang hoàn tiền';
      case 'REFUNDED':
        return 'Đã hoàn tiền';
      default:
        return paymentStatus;
    }
  }

  factory OrderModel.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final rawReturn = json['returnRequest'];
    final rawAddress = json['shippingAddressSnapshot'];
    final rawPayOs = json['payOsPaymentInfo'];

    return OrderModel(
      id: json['id']?.toString() ?? '',
      orderNo: json['orderNo']?.toString() ?? '',
      checkoutSessionId: json['checkoutSessionId']?.toString(),
      shopId: json['shopId']?.toString() ?? '',
      shopName: json['shopName']?.toString(),
      shippingAddressSnapshot: rawAddress is Map<String, dynamic>
          ? OrderAddressSnapshotModel.fromJson(rawAddress)
          : null,
      paymentMethod: json['paymentMethod']?.toString() ?? 'COD',
      paymentStatus: json['paymentStatus']?.toString() ?? 'PENDING',
      orderStatus: json['orderStatus']?.toString() ?? 'PENDING',
      subtotal: (json['subtotal'] as num?) ??
          num.tryParse('${json['subtotal']}') ??
          0,
      shippingFee: (json['shippingFee'] as num?) ??
          num.tryParse('${json['shippingFee']}') ??
          0,
      totalAmount: (json['totalAmount'] as num?) ??
          num.tryParse('${json['totalAmount']}') ??
          0,
      voucherCode: json['voucherCode']?.toString(),
      voucherScope: json['voucherScope']?.toString(),
      productDiscountAmount: (json['productDiscountAmount'] as num?) ??
          num.tryParse('${json['productDiscountAmount']}') ??
          0,
      shippingDiscountAmount: (json['shippingDiscountAmount'] as num?) ??
          num.tryParse('${json['shippingDiscountAmount']}') ??
          0,
      shippingOrderCode: json['shippingOrderCode']?.toString(),
      shippingServiceCode: json['shippingServiceCode']?.toString(),
      shippingTrackingUrl: json['shippingTrackingUrl']?.toString(),
      payOsCheckoutUrl: json['payOsCheckoutUrl']?.toString(),
      payOsExpiresAt: json['payOsExpiresAt'] != null
          ? DateTime.tryParse(json['payOsExpiresAt'].toString())
          : null,
      payOsPaymentInfo: rawPayOs is Map<String, dynamic>
          ? OrderPayOsResumeInfoModel.fromJson(rawPayOs)
          : null,
      buyerNote: json['buyerNote']?.toString(),
      cancelledReason: json['cancelledReason']?.toString(),
      cancelledAt: json['cancelledAt'] != null
          ? DateTime.tryParse(json['cancelledAt'].toString())
          : null,
      bankName: json['bankName']?.toString(),
      bankAccountNumber: json['bankAccountNumber']?.toString(),
      bankAccountName: json['bankAccountName']?.toString(),
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now(),
      deliveredAt: json['deliveredAt'] != null
          ? DateTime.tryParse(json['deliveredAt'].toString())
          : null,
      completedAt: json['completedAt'] != null
          ? DateTime.tryParse(json['completedAt'].toString())
          : null,
      isPreOrder: json['isPreOrder'] as bool? ?? false,
      preOrderLeadDays: (json['preOrderLeadDays'] as num?)?.toInt(),
      expectedShipDate: json['expectedShipDate']?.toString(),
      returnRequest: rawReturn is Map<String, dynamic>
          ? ReturnRequestSummaryModel.fromJson(rawReturn)
          : null,
      items: rawItems is List
          ? rawItems
              .whereType<Map<String, dynamic>>()
              .map(OrderItemModel.fromJson)
              .toList()
          : const <OrderItemModel>[],
    );
  }
}
