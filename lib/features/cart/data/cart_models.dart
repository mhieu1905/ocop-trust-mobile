/// Single cart item matching `CartItemResponseDto`.
class CartItemModel {
  const CartItemModel({
    required this.id,
    required this.productVariantId,
    required this.productName,
    required this.variantTitle,
    required this.price,
    required this.quantity,
    required this.totalPrice,
    required this.stock,
    required this.shopId,
    required this.shopName,
    this.sku,
    this.imageUrl,
    this.isPreOrder = false,
    this.preOrderLeadDays,
  });

  final String id;
  final String productVariantId;
  final String productName;
  final String variantTitle;
  final String? sku;
  final num price;
  final int quantity;
  final num totalPrice;
  final int stock;
  final String? imageUrl;
  final String shopId;
  final String shopName;
  final bool isPreOrder;
  final int? preOrderLeadDays;

  factory CartItemModel.fromJson(Map<String, dynamic> json) {
    return CartItemModel(
      id: json['id']?.toString() ?? '',
      productVariantId: json['productVariantId']?.toString() ?? '',
      productName: json['productName']?.toString() ?? '',
      variantTitle: json['variantTitle']?.toString() ?? '',
      sku: json['sku']?.toString(),
      price: (json['price'] as num?) ?? num.tryParse('${json['price']}') ?? 0,
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      totalPrice: (json['totalPrice'] as num?) ??
          num.tryParse('${json['totalPrice']}') ??
          0,
      stock: (json['stock'] as num?)?.toInt() ?? 0,
      imageUrl: json['imageUrl']?.toString(),
      shopId: json['shopId']?.toString() ?? '',
      shopName: json['shopName']?.toString() ?? '',
      isPreOrder: json['isPreOrder'] as bool? ?? false,
      preOrderLeadDays: (json['preOrderLeadDays'] as num?)?.toInt(),
    );
  }
}

/// Items grouped by OCOP Shop matching `ShopCartGroupDto`.
class ShopCartGroupModel {
  const ShopCartGroupModel({
    required this.shopId,
    required this.shopName,
    required this.items,
    required this.shopTotal,
  });

  final String shopId;
  final String shopName;
  final List<CartItemModel> items;
  final num shopTotal;

  factory ShopCartGroupModel.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    return ShopCartGroupModel(
      shopId: json['shopId']?.toString() ?? '',
      shopName: json['shopName']?.toString() ?? '',
      items: rawItems is List
          ? rawItems
              .whereType<Map<String, dynamic>>()
              .map(CartItemModel.fromJson)
              .toList()
          : const <CartItemModel>[],
      shopTotal: (json['shopTotal'] as num?) ??
          num.tryParse('${json['shopTotal']}') ??
          0,
    );
  }
}

/// Complete multi-vendor shopping cart matching `CartResponseDto`.
class CartModel {
  const CartModel({
    required this.id,
    required this.totalItems,
    required this.totalQuantity,
    required this.totalAmount,
    required this.shopGroups,
  });

  static const CartModel empty = CartModel(
    id: '',
    totalItems: 0,
    totalQuantity: 0,
    totalAmount: 0,
    shopGroups: <ShopCartGroupModel>[],
  );

  final String id;
  final int totalItems;
  final int totalQuantity;
  final num totalAmount;
  final List<ShopCartGroupModel> shopGroups;

  bool get isEmpty => shopGroups.isEmpty || totalQuantity == 0;

  /// All cart item UUIDs currently present across every shop group.
  Set<String> get allItemIds => <String>{
        for (final group in shopGroups)
          for (final item in group.items) item.id,
      };

  /// Finds the cart item matching [productVariantId], if present.
  CartItemModel? findItemByVariantId(String productVariantId) {
    for (final group in shopGroups) {
      for (final item in group.items) {
        if (item.productVariantId == productVariantId) {
          return item;
        }
      }
    }
    return null;
  }

  /// Returns a derived [CartModel] containing only items in [selectedIds].
  CartModel subsetByItemIds(Set<String> selectedIds) {
    if (selectedIds.isEmpty) {
      return CartModel.empty;
    }
    final filteredGroups = <ShopCartGroupModel>[];
    var totalItemsCount = 0;
    var totalQtyCount = 0;
    num totalSum = 0;

    for (final group in shopGroups) {
      final matchedItems =
          group.items.where((item) => selectedIds.contains(item.id)).toList();
      if (matchedItems.isEmpty) {
        continue;
      }
      num groupSum = 0;
      for (final item in matchedItems) {
        groupSum += item.totalPrice;
        totalQtyCount += item.quantity;
      }
      totalItemsCount += matchedItems.length;
      totalSum += groupSum;
      filteredGroups.add(
        ShopCartGroupModel(
          shopId: group.shopId,
          shopName: group.shopName,
          items: matchedItems,
          shopTotal: groupSum,
        ),
      );
    }

    return CartModel(
      id: id,
      totalItems: totalItemsCount,
      totalQuantity: totalQtyCount,
      totalAmount: totalSum,
      shopGroups: filteredGroups,
    );
  }

  factory CartModel.fromJson(Map<String, dynamic> json) {
    final rawGroups = json['shopGroups'];
    return CartModel(
      id: json['id']?.toString() ?? '',
      totalItems: (json['totalItems'] as num?)?.toInt() ?? 0,
      totalQuantity: (json['totalQuantity'] as num?)?.toInt() ?? 0,
      totalAmount: (json['totalAmount'] as num?) ??
          num.tryParse('${json['totalAmount']}') ??
          0,
      shopGroups: rawGroups is List
          ? rawGroups
              .whereType<Map<String, dynamic>>()
              .map(ShopCartGroupModel.fromJson)
              .toList()
          : const <ShopCartGroupModel>[],
    );
  }
}
