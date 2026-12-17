/// Pending purchased item awaiting buyer review (`GET /me/reviews/pending`).
class PendingReviewItemModel {
  const PendingReviewItemModel({
    required this.orderItemId,
    required this.orderId,
    required this.orderNo,
    required this.productId,
    required this.productName,
    required this.variantTitle,
    required this.price,
    required this.quantity,
    required this.totalPrice,
    this.sku,
    this.imageUrl,
    this.deliveredAt,
  });

  final String orderItemId;
  final String orderId;
  final String orderNo;
  final String productId;
  final String productName;
  final String variantTitle;
  final String? sku;
  final num price;
  final int quantity;
  final num totalPrice;
  final String? imageUrl;
  final DateTime? deliveredAt;

  factory PendingReviewItemModel.fromJson(Map<String, dynamic> json) {
    return PendingReviewItemModel(
      orderItemId: json['orderItemId']?.toString() ?? '',
      orderId: json['orderId']?.toString() ?? '',
      orderNo: json['orderNo']?.toString() ?? '',
      productId: json['productId']?.toString() ?? '',
      productName: json['productName']?.toString() ?? '',
      variantTitle: json['variantTitle']?.toString() ?? '',
      sku: json['sku']?.toString(),
      price: (json['price'] as num?) ?? num.tryParse('${json['price']}') ?? 0,
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      totalPrice: (json['totalPrice'] as num?) ??
          num.tryParse('${json['totalPrice']}') ??
          0,
      imageUrl: json['imageUrl']?.toString(),
      deliveredAt: json['deliveredAt'] != null
          ? DateTime.tryParse(json['deliveredAt'].toString())
          : null,
    );
  }
}

/// Review authored by the authenticated buyer (`GET /me/reviews`).
class MyReviewModel {
  const MyReviewModel({
    required this.id,
    required this.productId,
    required this.orderItemId,
    required this.rating,
    required this.createdAt,
    this.productName,
    this.content,
    this.imageUrls = const <String>[],
    this.sellerReply,
    this.repliedAt,
    this.editedAt,
  });

  final String id;
  final String productId;
  final String? productName;
  final String orderItemId;
  final int rating;
  final String? content;
  final List<String> imageUrls;
  final String? sellerReply;
  final DateTime? repliedAt;
  final DateTime? editedAt;
  final DateTime createdAt;

  /// Matches backend 30-day review edit window.
  bool get canEdit => DateTime.now().difference(createdAt).inDays <= 30;

  factory MyReviewModel.fromJson(Map<String, dynamic> json) {
    final rawImages = json['imageUrls'];
    return MyReviewModel(
      id: json['id']?.toString() ?? '',
      productId: json['productId']?.toString() ?? '',
      productName: json['productName']?.toString(),
      orderItemId: json['orderItemId']?.toString() ?? '',
      rating: (json['rating'] as num?)?.toInt() ?? 5,
      content: json['content']?.toString(),
      imageUrls: rawImages is List
          ? rawImages
              .map((e) => e.toString())
              .where((e) => e.isNotEmpty)
              .toList()
          : const <String>[],
      sellerReply: json['sellerReply']?.toString(),
      repliedAt: json['repliedAt'] != null
          ? DateTime.tryParse(json['repliedAt'].toString())
          : null,
      editedAt: json['editedAt'] != null
          ? DateTime.tryParse(json['editedAt'].toString())
          : null,
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}
