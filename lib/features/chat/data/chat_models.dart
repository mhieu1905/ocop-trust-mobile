/// Navigation arguments for opening `/chats/:id` with optional context card.
class ChatRoomRouteArgs {
  const ChatRoomRouteArgs({
    this.shopName,
    this.shopLogoUrl,
    this.contextProductId,
    this.contextProductName,
    this.contextOrderId,
    this.contextOrderNo,
  });

  final String? shopName;
  final String? shopLogoUrl;
  final String? contextProductId;
  final String? contextProductName;
  final String? contextOrderId;
  final String? contextOrderNo;
}

/// 1-on-1 Buyer <-> Seller conversation summary matching `ConversationResponseDto`.
class ChatConversationModel {
  const ChatConversationModel({
    required this.id,
    required this.buyerId,
    required this.shopId,
    required this.sellerUserId,
    required this.unreadCount,
    required this.createdAt,
    this.buyerName,
    this.buyerAvatarUrl,
    this.shopName,
    this.shopLogoUrl,
    this.lastMessagePreview,
    this.lastMessageAt,
  });

  final String id;
  final String buyerId;
  final String shopId;
  final String sellerUserId;
  final String? buyerName;
  final String? buyerAvatarUrl;
  final String? shopName;
  final String? shopLogoUrl;
  final String? lastMessagePreview;
  final DateTime? lastMessageAt;
  final int unreadCount;
  final DateTime createdAt;

  String get displayShopName =>
      (shopName != null && shopName!.trim().isNotEmpty)
          ? shopName!.trim()
          : 'Gian hàng OCOP';

  factory ChatConversationModel.fromJson(Map<String, dynamic> json) {
    return ChatConversationModel(
      id: json['id']?.toString() ?? '',
      buyerId: json['buyerId']?.toString() ?? '',
      shopId: json['shopId']?.toString() ?? '',
      sellerUserId: json['sellerUserId']?.toString() ?? '',
      buyerName: json['buyerName']?.toString(),
      buyerAvatarUrl: json['buyerAvatarUrl']?.toString(),
      shopName: json['shopName']?.toString(),
      shopLogoUrl: json['shopLogoUrl']?.toString(),
      lastMessagePreview: json['lastMessagePreview']?.toString(),
      lastMessageAt: json['lastMessageAt'] != null
          ? DateTime.tryParse(json['lastMessageAt'].toString())
          : null,
      unreadCount: (json['unreadCount'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

/// Embedded OCOP product context card inside a chat message.
class ChatContextProductModel {
  const ChatContextProductModel({
    required this.id,
    required this.name,
    required this.ocopStar,
    this.thumbnailUrl,
    this.price,
  });

  final String id;
  final String name;
  final int ocopStar;
  final String? thumbnailUrl;
  final num? price;

  factory ChatContextProductModel.fromJson(Map<String, dynamic> json) {
    final rawImage = json['thumbnailUrl'] ?? json['imageUrl'];
    final rawPrice = json['minPrice'] ?? json['price'];
    final parsedPrice = rawPrice is num
        ? rawPrice
        : rawPrice != null
            ? num.tryParse(rawPrice.toString())
            : null;
    return ChatContextProductModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      ocopStar: (json['ocopStar'] as num?)?.toInt() ?? 3,
      thumbnailUrl: rawImage?.toString().trim().isNotEmpty == true
          ? rawImage.toString().trim()
          : null,
      price: parsedPrice,
    );
  }
}

/// Embedded order context card inside a chat message.
class ChatContextOrderModel {
  const ChatContextOrderModel({
    required this.id,
    required this.orderNo,
    required this.orderStatus,
    required this.totalAmount,
  });

  final String id;
  final String orderNo;
  final String orderStatus;
  final num totalAmount;

  factory ChatContextOrderModel.fromJson(Map<String, dynamic> json) {
    return ChatContextOrderModel(
      id: json['id']?.toString() ?? '',
      orderNo: json['orderNo']?.toString() ?? '',
      orderStatus: json['orderStatus']?.toString() ?? '',
      totalAmount: (json['totalAmount'] as num?) ??
          num.tryParse('${json['totalAmount']}') ??
          0,
    );
  }
}

/// Single chat message matching `MessageResponseDto`.
class ChatMessageModel {
  const ChatMessageModel({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.createdAt,
    this.senderName,
    this.content,
    this.imageUrls = const <String>[],
    this.contextType,
    this.contextProductId,
    this.contextProduct,
    this.contextOrderId,
    this.contextOrder,
    this.readAt,
  });

  final String id;
  final String conversationId;
  final String senderId;
  final String? senderName;
  final String? content;
  final List<String> imageUrls;
  final String? contextType;
  final String? contextProductId;
  final ChatContextProductModel? contextProduct;
  final String? contextOrderId;
  final ChatContextOrderModel? contextOrder;
  final DateTime? readAt;
  final DateTime createdAt;

  factory ChatMessageModel.fromJson(Map<String, dynamic> json) {
    final rawImages = json['imageUrls'];
    final rawProduct = json['contextProduct'];
    final rawOrder = json['contextOrder'];
    return ChatMessageModel(
      id: json['id']?.toString() ?? '',
      conversationId: json['conversationId']?.toString() ?? '',
      senderId: json['senderId']?.toString() ?? '',
      senderName: json['senderName']?.toString(),
      content: json['content']?.toString(),
      imageUrls: rawImages is List
          ? rawImages
              .map((e) => e.toString())
              .where((e) => e.isNotEmpty)
              .toList()
          : const <String>[],
      contextType: json['contextType']?.toString(),
      contextProductId: json['contextProductId']?.toString(),
      contextProduct: rawProduct is Map<String, dynamic>
          ? ChatContextProductModel.fromJson(rawProduct)
          : null,
      contextOrderId: json['contextOrderId']?.toString(),
      contextOrder: rawOrder is Map<String, dynamic>
          ? ChatContextOrderModel.fromJson(rawOrder)
          : null,
      readAt: json['readAt'] != null
          ? DateTime.tryParse(json['readAt'].toString())
          : null,
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}
