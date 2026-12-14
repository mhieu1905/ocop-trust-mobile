import '../../../core/utils/formatters.dart';

/// Voucher entity matching `Voucher` returned by `GET /vouchers/available`.
class VoucherModel {
  const VoucherModel({
    required this.id,
    required this.code,
    required this.name,
    required this.scope,
    required this.type,
    required this.discountType,
    required this.discountValue,
    this.description,
    this.shopId,
    this.maxDiscountAmount,
    this.minOrderValue = 0,
    this.usageLimit,
    this.usedCount = 0,
    this.usagePerUser = 1,
    this.startAt,
    this.endAt,
  });

  final String id;
  final String code;
  final String name;
  final String? description;
  final String scope; // PLATFORM | SHOP
  final String? shopId;
  final String type; // PRODUCT_DISCOUNT | SHIPPING_DISCOUNT
  final String discountType; // PERCENTAGE | FIXED_AMOUNT
  final num discountValue;
  final num? maxDiscountAmount;
  final num minOrderValue;
  final int? usageLimit;
  final int usedCount;
  final int usagePerUser;
  final DateTime? startAt;
  final DateTime? endAt;

  bool get isShippingVoucher => type.toUpperCase() == 'SHIPPING_DISCOUNT';
  bool get isPlatformVoucher => scope.toUpperCase() == 'PLATFORM';

  String get badgeLabel => isShippingVoucher
      ? 'Freeship'
      : (isPlatformVoucher ? 'Voucher Sàn' : 'Voucher Shop');

  String get discountSummary {
    if (discountType.toUpperCase() == 'PERCENTAGE') {
      final capText = (maxDiscountAmount != null && maxDiscountAmount! > 0)
          ? ' (tối đa ${AppFormatters.formatVnd(maxDiscountAmount!)})'
          : '';
      return 'Giảm ${discountValue.toInt()}%$capText';
    }
    return 'Giảm ${AppFormatters.formatVnd(discountValue)}';
  }

  factory VoucherModel.fromJson(Map<String, dynamic> json) {
    return VoucherModel(
      id: json['id']?.toString() ?? '',
      code: json['code']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString(),
      scope: json['scope']?.toString() ?? 'PLATFORM',
      shopId: json['shopId']?.toString(),
      type: json['type']?.toString() ?? 'PRODUCT_DISCOUNT',
      discountType: json['discountType']?.toString() ?? 'FIXED_AMOUNT',
      discountValue: (json['discountValue'] as num?) ??
          num.tryParse('${json['discountValue']}') ??
          0,
      maxDiscountAmount: json['maxDiscountAmount'] != null
          ? (json['maxDiscountAmount'] as num?) ??
              num.tryParse('${json['maxDiscountAmount']}')
          : null,
      minOrderValue: (json['minOrderValue'] as num?) ??
          num.tryParse('${json['minOrderValue']}') ??
          0,
      usageLimit: (json['usageLimit'] as num?)?.toInt(),
      usedCount: (json['usedCount'] as num?)?.toInt() ?? 0,
      usagePerUser: (json['usagePerUser'] as num?)?.toInt() ?? 1,
      startAt: json['startAt'] != null
          ? DateTime.tryParse(json['startAt'].toString())
          : null,
      endAt: json['endAt'] != null
          ? DateTime.tryParse(json['endAt'].toString())
          : null,
    );
  }
}

/// Discount calculation preview returned by `POST /vouchers/preview`.
class VoucherPreviewResultModel {
  const VoucherPreviewResultModel({
    required this.code,
    required this.scope,
    required this.type,
    required this.productDiscountAmount,
    required this.shippingDiscountAmount,
    required this.totalDiscountAmount,
  });

  final String code;
  final String scope;
  final String type;
  final num productDiscountAmount;
  final num shippingDiscountAmount;
  final num totalDiscountAmount;

  factory VoucherPreviewResultModel.fromJson(Map<String, dynamic> json) {
    return VoucherPreviewResultModel(
      code: json['code']?.toString() ?? '',
      scope: json['scope']?.toString() ?? 'PLATFORM',
      type: json['type']?.toString() ?? 'PRODUCT_DISCOUNT',
      productDiscountAmount: (json['productDiscountAmount'] as num?) ??
          num.tryParse('${json['productDiscountAmount']}') ??
          0,
      shippingDiscountAmount: (json['shippingDiscountAmount'] as num?) ??
          num.tryParse('${json['shippingDiscountAmount']}') ??
          0,
      totalDiscountAmount: (json['totalDiscountAmount'] as num?) ??
          num.tryParse('${json['totalDiscountAmount']}') ??
          0,
    );
  }
}
