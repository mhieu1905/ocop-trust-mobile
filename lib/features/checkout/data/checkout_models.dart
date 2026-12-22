/// Optional navigation arguments passed when opening `/checkout`.
class CheckoutRouteArgs {
  const CheckoutRouteArgs({this.cartItemIds});

  final List<String>? cartItemIds;
}

/// Carrier shipping option returned in `POST /orders/preview-shipping`.
class ShippingServiceOptionModel {
  const ShippingServiceOptionModel({
    required this.serviceCode,
    required this.serviceName,
    required this.fee,
    this.estimatedDeliveryTime,
  });

  final String serviceCode;
  final String serviceName;
  final num fee;
  final String? estimatedDeliveryTime;

  factory ShippingServiceOptionModel.fromJson(Map<String, dynamic> json) {
    final estimatedTime = json['estimatedTime']?.toString().trim();
    final legacyTime = json['estimatedDeliveryTime']?.toString().trim();
    return ShippingServiceOptionModel(
      serviceCode: json['serviceCode']?.toString() ?? '',
      serviceName: json['serviceName']?.toString() ?? 'Giao hàng tiêu chuẩn',
      fee: (json['fee'] as num?) ?? num.tryParse('${json['fee']}') ?? 0,
      estimatedDeliveryTime: estimatedTime != null && estimatedTime.isNotEmpty
          ? estimatedTime
          : legacyTime,
    );
  }
}

/// Per-shop shipping breakdown from `POST /orders/preview-shipping`.
class ShopShippingPreviewModel {
  const ShopShippingPreviewModel({
    required this.shopId,
    required this.shopName,
    required this.subtotal,
    required this.totalWeightGram,
    required this.shippingFee,
    required this.selectedServiceCode,
    this.groupKey,
    this.isPreOrder = false,
    this.preOrderLeadDays,
    this.expectedShipDate,
    this.shopProvince,
    this.shopWard,
    this.availableServices = const <ShippingServiceOptionModel>[],
  });

  final String? groupKey;
  final String shopId;
  final String shopName;
  final String? shopProvince;
  final String? shopWard;
  final bool isPreOrder;
  final int? preOrderLeadDays;
  final String? expectedShipDate;
  final num subtotal;
  final int totalWeightGram;
  final num shippingFee;
  final String selectedServiceCode;
  final List<ShippingServiceOptionModel> availableServices;

  String get effectiveGroupKey =>
      (groupKey != null && groupKey!.isNotEmpty)
          ? groupKey!
          : '$shopId:${isPreOrder ? 'preorder' : 'standard'}';

  String? get originLabel {
    final parts = <String>[
      if (shopWard != null && shopWard!.trim().isNotEmpty) shopWard!.trim(),
      if (shopProvince != null && shopProvince!.trim().isNotEmpty)
        shopProvince!.trim(),
    ];
    return parts.isNotEmpty ? parts.join(', ') : null;
  }

  factory ShopShippingPreviewModel.fromJson(Map<String, dynamic> json) {
    final rawServices = json['availableServices'];
    return ShopShippingPreviewModel(
      groupKey: json['groupKey']?.toString(),
      shopId: json['shopId']?.toString() ?? '',
      shopName: json['shopName']?.toString() ?? '',
      shopProvince: json['shopProvince']?.toString(),
      shopWard: json['shopWard']?.toString(),
      isPreOrder: json['isPreOrder'] as bool? ?? false,
      preOrderLeadDays: (json['preOrderLeadDays'] as num?)?.toInt(),
      expectedShipDate: json['expectedShipDate']?.toString(),
      subtotal: (json['subtotal'] as num?) ??
          num.tryParse('${json['subtotal']}') ??
          0,
      totalWeightGram: (json['totalWeightGram'] as num?)?.toInt() ?? 0,
      shippingFee: (json['shippingFee'] as num?) ??
          num.tryParse('${json['shippingFee']}') ??
          0,
      selectedServiceCode: json['selectedServiceCode']?.toString() ?? '',
      availableServices: rawServices is List
          ? rawServices
              .whereType<Map<String, dynamic>>()
              .map(ShippingServiceOptionModel.fromJson)
              .toList()
          : const <ShippingServiceOptionModel>[],
    );
  }
}

/// Full shipping preview response from `POST /orders/preview-shipping`.
class ShippingPreviewResponse {
  const ShippingPreviewResponse({
    required this.totalShippingFee,
    required this.shops,
  });

  final num totalShippingFee;
  final List<ShopShippingPreviewModel> shops;

  factory ShippingPreviewResponse.fromJson(Map<String, dynamic> json) {
    final rawShops = json['shops'];
    return ShippingPreviewResponse(
      totalShippingFee: (json['totalShippingFee'] as num?) ??
          num.tryParse('${json['totalShippingFee']}') ??
          0,
      shops: rawShops is List
          ? rawShops
              .whereType<Map<String, dynamic>>()
              .map(ShopShippingPreviewModel.fromJson)
              .toList()
          : const <ShopShippingPreviewModel>[],
    );
  }
}

/// Bank transfer metadata returned by PayOS for inline VietQR payment.
class PayOsPaymentInfoModel {
  const PayOsPaymentInfoModel({
    required this.amount,
    this.bin,
    this.accountNumber,
    this.accountName,
    this.description,
  });

  final String? bin;
  final String? accountNumber;
  final String? accountName;
  final num amount;
  final String? description;

  factory PayOsPaymentInfoModel.fromJson(Map<String, dynamic> json) {
    return PayOsPaymentInfoModel(
      bin: json['bin']?.toString(),
      accountNumber: json['accountNumber']?.toString(),
      accountName: json['accountName']?.toString(),
      amount: (json['amount'] as num?) ?? num.tryParse('${json['amount']}') ?? 0,
      description: json['description']?.toString(),
    );
  }
}

/// Minimal child order summary returned in `CheckoutResponseDto.orders`.
class CheckoutOrderSummary {
  const CheckoutOrderSummary({
    required this.id,
    required this.orderNo,
    required this.orderStatus,
    required this.paymentStatus,
    required this.totalAmount,
    this.shopName,
    this.cancelledReason,
    this.payOsExpiresAt,
  });

  final String id;
  final String orderNo;
  final String orderStatus;
  final String paymentStatus;
  final num totalAmount;
  final String? shopName;
  final String? cancelledReason;
  final DateTime? payOsExpiresAt;

  bool get isPaid => paymentStatus.toUpperCase() == 'PAID';

  factory CheckoutOrderSummary.fromJson(Map<String, dynamic> json) {
    return CheckoutOrderSummary(
      id: json['id']?.toString() ?? '',
      orderNo: json['orderNo']?.toString() ?? '',
      orderStatus: json['orderStatus']?.toString() ?? 'PENDING',
      paymentStatus: json['paymentStatus']?.toString() ?? 'PENDING',
      totalAmount: (json['totalAmount'] as num?) ??
          num.tryParse('${json['totalAmount']}') ??
          0,
      shopName: json['shopName']?.toString(),
      cancelledReason: json['cancelledReason']?.toString(),
      payOsExpiresAt: DateTime.tryParse('${json['payOsExpiresAt']}'),
    );
  }
}

/// Complete checkout response matching `CheckoutResponseDto`.
class CheckoutResponseModel {
  const CheckoutResponseModel({
    required this.checkoutSessionId,
    required this.totalAmount,
    required this.paymentMethod,
    required this.orders,
    this.paymentUrl,
    this.payOsOrderCode,
    this.qrCode,
    this.qrImageUrl,
    this.paymentInfo,
  });

  final String checkoutSessionId;
  final num totalAmount;
  final String paymentMethod;
  final String? paymentUrl;
  final int? payOsOrderCode;
  final String? qrCode;
  final String? qrImageUrl;
  final PayOsPaymentInfoModel? paymentInfo;
  final List<CheckoutOrderSummary> orders;

  factory CheckoutResponseModel.fromJson(Map<String, dynamic> json) {
    final rawOrders = json['orders'];
    final rawPaymentInfo = json['paymentInfo'];
    return CheckoutResponseModel(
      checkoutSessionId: json['checkoutSessionId']?.toString() ?? '',
      totalAmount: (json['totalAmount'] as num?) ??
          num.tryParse('${json['totalAmount']}') ??
          0,
      paymentMethod: json['paymentMethod']?.toString() ?? 'COD',
      paymentUrl: json['paymentUrl']?.toString(),
      payOsOrderCode: (json['payOsOrderCode'] as num?)?.toInt(),
      qrCode: json['qrCode']?.toString(),
      qrImageUrl: json['qrImageUrl']?.toString(),
      paymentInfo: rawPaymentInfo is Map<String, dynamic>
          ? PayOsPaymentInfoModel.fromJson(rawPaymentInfo)
          : null,
      orders: rawOrders is List
          ? rawOrders
              .whereType<Map<String, dynamic>>()
              .map(CheckoutOrderSummary.fromJson)
              .toList()
          : const <CheckoutOrderSummary>[],
    );
  }
}
