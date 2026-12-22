import '../../../core/network/api_envelope.dart';

/// Category node matching `AdminCategoryResponseDto` from `GET /categories`.
class CategoryModel {
  const CategoryModel({
    required this.id,
    required this.name,
    required this.slug,
    this.parentId,
    this.productType,
    this.sortOrder = 0,
    this.isActive = true,
    this.children = const <CategoryModel>[],
  });

  final String id;
  final String name;
  final String slug;
  final String? parentId;
  final String? productType;
  final int sortOrder;
  final bool isActive;
  final List<CategoryModel> children;

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    final rawChildren = json['children'];
    return CategoryModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      parentId: json['parentId']?.toString(),
      productType: json['productType']?.toString(),
      sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 0,
      isActive: json['isActive'] as bool? ?? true,
      children: rawChildren is List
          ? rawChildren
              .whereType<Map<String, dynamic>>()
              .map(CategoryModel.fromJson)
              .toList()
          : const <CategoryModel>[],
    );
  }
}

/// Embedded shop summary returned inside `ProductResponseDto.shop`.
class ProductShopSummary {
  const ProductShopSummary({
    required this.id,
    required this.name,
    this.logoUrl,
    this.province,
    this.followerCount = 0,
    this.totalProducts = 0,
    this.averageRating = 0,
    this.totalReviews = 0,
    this.createdAt,
  });

  final String id;
  final String name;
  final String? logoUrl;
  final String? province;
  final int followerCount;
  final int totalProducts;
  final double averageRating;
  final int totalReviews;
  final DateTime? createdAt;

  factory ProductShopSummary.fromJson(Map<String, dynamic> json) {
    return ProductShopSummary(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      logoUrl: json['logoUrl']?.toString(),
      province: json['province']?.toString(),
      followerCount: (json['followerCount'] as num?)?.toInt() ?? 0,
      totalProducts: (json['totalProducts'] as num?)?.toInt() ?? 0,
      averageRating: (json['averageRating'] as num?)?.toDouble() ??
          double.tryParse('${json['averageRating']}') ??
          0,
      totalReviews: (json['totalReviews'] as num?)?.toInt() ?? 0,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
    );
  }
}

/// Product variant matching `ProductVariantResponseDto`.
class ProductVariantModel {
  const ProductVariantModel({
    required this.id,
    required this.productId,
    required this.name,
    required this.price,
    required this.stock,
    required this.weightGram,
    this.sku,
    this.originalPrice,
    this.imageUrl,
  });

  final String id;
  final String productId;
  final String name;
  final String? sku;
  final num price;
  final num? originalPrice;
  final int stock;
  final int weightGram;
  final String? imageUrl;

  bool get isInStock => stock > 0;

  bool get hasDiscount =>
      originalPrice != null && originalPrice! > price && price > 0;

  factory ProductVariantModel.fromJson(Map<String, dynamic> json) {
    return ProductVariantModel(
      id: json['id']?.toString() ?? '',
      productId: json['productId']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      sku: json['sku']?.toString(),
      price: (json['price'] as num?) ?? num.tryParse('${json['price']}') ?? 0,
      originalPrice: json['originalPrice'] != null
          ? (json['originalPrice'] as num?) ??
              num.tryParse('${json['originalPrice']}')
          : null,
      stock: (json['stock'] as num?)?.toInt() ?? 0,
      weightGram: (json['weightGram'] as num?)?.toInt() ?? 0,
      imageUrl: json['imageUrl']?.toString(),
    );
  }
}

/// Product entity matching `ProductResponseDto` from `GET /products` & `GET /products/:id`.
class ProductModel {
  const ProductModel({
    required this.id,
    required this.shopId,
    required this.categoryId,
    required this.name,
    required this.originProvince,
    required this.originLocation,
    required this.ocopStar,
    required this.manufactureDate,
    required this.shelfLifeMonths,
    this.shopName,
    this.shop,
    this.categoryName,
    this.description,
    this.mediaUrls = const <String>[],
    this.averageRating = 0,
    this.totalReviews = 0,
    this.originStory,
    this.standard,
    this.ocopCertificateNo,
    this.ocopCertificateIssuer,
    this.ocopCertificateExpiresAt,
    this.traceabilityHash,
    this.blockchainStatus,
    this.txHash,
    this.isPreOrder = false,
    this.preOrderLeadDays,
    this.variants = const <ProductVariantModel>[],
  });

  final String id;
  final String shopId;
  final String? shopName;
  final ProductShopSummary? shop;
  final String categoryId;
  final String? categoryName;
  final String name;
  final String? description;
  final List<String> mediaUrls;
  final double averageRating;
  final int totalReviews;
  final String originProvince;
  final String originLocation;
  final String? originStory;
  final int ocopStar;
  final String manufactureDate;
  final int shelfLifeMonths;
  final String? standard;
  final String? ocopCertificateNo;
  final String? ocopCertificateIssuer;
  final String? ocopCertificateExpiresAt;
  final String? traceabilityHash;
  final String? blockchainStatus;
  final String? txHash;
  final bool isPreOrder;
  final int? preOrderLeadDays;
  final List<ProductVariantModel> variants;

  String? get displayImageUrl {
    for (final url in mediaUrls) {
      if (url.trim().isNotEmpty) {
        return url;
      }
    }
    for (final variant in variants) {
      if (variant.imageUrl != null && variant.imageUrl!.trim().isNotEmpty) {
        return variant.imageUrl;
      }
    }
    return null;
  }

  String get displayShopName {
    if (shop != null && shop!.name.isNotEmpty) {
      return shop!.name;
    }
    if (shopName != null && shopName!.isNotEmpty) {
      return shopName!;
    }
    return 'Gian hàng OCOP';
  }

  num get minPrice {
    if (variants.isEmpty) {
      return 0;
    }
    return variants
        .map((v) => v.price)
        .reduce((a, b) => a < b ? a : b);
  }

  num? get minOriginalPrice {
    final discounted = variants.where((v) => v.hasDiscount).toList();
    if (discounted.isEmpty) {
      return null;
    }
    return discounted
        .map((v) => v.originalPrice!)
        .reduce((a, b) => a < b ? a : b);
  }

  int get totalStock => variants.fold<int>(0, (sum, v) => sum + v.stock);

  factory ProductModel.fromJson(Map<String, dynamic> json) {
    final rawMedia = json['mediaUrls'];
    final rawVariants = json['variants'];
    final rawShop = json['shop'];
    return ProductModel(
      id: json['id']?.toString() ?? '',
      shopId: json['shopId']?.toString() ?? '',
      shopName: json['shopName']?.toString(),
      shop: rawShop is Map<String, dynamic>
          ? ProductShopSummary.fromJson(rawShop)
          : null,
      categoryId: json['categoryId']?.toString() ?? '',
      categoryName: json['categoryName']?.toString(),
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString(),
      mediaUrls: rawMedia is List
          ? rawMedia.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
          : const <String>[],
      averageRating: (json['averageRating'] as num?)?.toDouble() ??
          double.tryParse('${json['averageRating']}') ??
          0,
      totalReviews: (json['totalReviews'] as num?)?.toInt() ?? 0,
      originProvince: json['originProvince']?.toString() ?? '',
      originLocation: json['originLocation']?.toString() ?? '',
      originStory: json['originStory']?.toString(),
      ocopStar: (json['ocopStar'] as num?)?.toInt() ?? 3,
      manufactureDate: json['manufactureDate']?.toString() ?? '',
      shelfLifeMonths: (json['shelfLifeMonths'] as num?)?.toInt() ?? 0,
      standard: json['standard']?.toString(),
      ocopCertificateNo: json['ocopCertificateNo']?.toString(),
      ocopCertificateIssuer: json['ocopCertificateIssuer']?.toString(),
      ocopCertificateExpiresAt: json['ocopCertificateExpiresAt']?.toString(),
      traceabilityHash: json['traceabilityHash']?.toString(),
      blockchainStatus: json['blockchainStatus']?.toString(),
      txHash: json['txHash']?.toString(),
      isPreOrder: json['isPreOrder'] as bool? ?? false,
      preOrderLeadDays: (json['preOrderLeadDays'] as num?)?.toInt(),
      variants: rawVariants is List
          ? rawVariants
              .whereType<Map<String, dynamic>>()
              .map(ProductVariantModel.fromJson)
              .toList()
          : const <ProductVariantModel>[],
    );
  }
}

/// Supported sort modes matching `CatalogProductSortBy` on the backend.
enum CatalogSortBy {
  newest('newest', 'Mới nhất'),
  priceAsc('price_asc', 'Giá tăng dần'),
  priceDesc('price_desc', 'Giá giảm dần'),
  ratingDesc('rating_desc', 'Đánh giá cao');

  const CatalogSortBy(this.apiValue, this.label);

  final String apiValue;
  final String label;
}

/// Filter & pagination state for `GET /products`.
class CatalogProductQuery {
  const CatalogProductQuery({
    this.page = 1,
    this.limit = 16,
    this.search,
    this.categoryId,
    this.ocopStar,
    this.originProvince,
    this.provinceCode,
    this.minPrice,
    this.maxPrice,
    this.isPreOrder,
    this.sortBy = CatalogSortBy.newest,
  });

  final int page;
  final int limit;
  final String? search;
  final String? categoryId;
  final int? ocopStar;
  final String? originProvince;
  final String? provinceCode;
  final num? minPrice;
  final num? maxPrice;
  final bool? isPreOrder;
  final CatalogSortBy sortBy;

  bool get hasActiveFilters =>
      (search != null && search!.trim().isNotEmpty) ||
      categoryId != null ||
      ocopStar != null ||
      (originProvince != null && originProvince!.trim().isNotEmpty) ||
      (provinceCode != null && provinceCode!.trim().isNotEmpty) ||
      minPrice != null ||
      maxPrice != null ||
      isPreOrder != null ||
      sortBy != CatalogSortBy.newest;

  CatalogProductQuery copyWith({
    int? page,
    int? limit,
    String? search,
    bool clearSearch = false,
    String? categoryId,
    bool clearCategory = false,
    int? ocopStar,
    bool clearOcopStar = false,
    String? originProvince,
    bool clearOriginProvince = false,
    String? provinceCode,
    bool clearProvinceCode = false,
    num? minPrice,
    bool clearMinPrice = false,
    num? maxPrice,
    bool clearMaxPrice = false,
    bool? isPreOrder,
    bool clearIsPreOrder = false,
    CatalogSortBy? sortBy,
  }) {
    return CatalogProductQuery(
      page: page ?? this.page,
      limit: limit ?? this.limit,
      search: clearSearch ? null : (search ?? this.search),
      categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
      ocopStar: clearOcopStar ? null : (ocopStar ?? this.ocopStar),
      originProvince: clearOriginProvince
          ? null
          : (originProvince ?? this.originProvince),
      provinceCode:
          clearProvinceCode ? null : (provinceCode ?? this.provinceCode),
      minPrice: clearMinPrice ? null : (minPrice ?? this.minPrice),
      maxPrice: clearMaxPrice ? null : (maxPrice ?? this.maxPrice),
      isPreOrder: clearIsPreOrder ? null : (isPreOrder ?? this.isPreOrder),
      sortBy: sortBy ?? this.sortBy,
    );
  }

  Map<String, dynamic> toQueryParameters() {
    return <String, dynamic>{
      'page': page,
      'limit': limit,
      'sortBy': sortBy.apiValue,
      if (search != null && search!.trim().isNotEmpty) 'search': search!.trim(),
      if (categoryId != null && categoryId!.isNotEmpty)
        'categoryId': categoryId,
      if (ocopStar != null) 'ocopStar': ocopStar,
      if (originProvince != null && originProvince!.trim().isNotEmpty)
        'originProvince': originProvince!.trim(),
      if (provinceCode != null && provinceCode!.trim().isNotEmpty)
        'provinceCode': provinceCode!.trim().toUpperCase(),
      if (minPrice != null) 'minPrice': minPrice,
      if (maxPrice != null) 'maxPrice': maxPrice,
      if (isPreOrder != null) 'isPreOrder': isPreOrder,
    };
  }
}

/// Smart product recommendation list matching `ProductRecommendationListResponseDto`.
class ProductRecommendationListModel {
  const ProductRecommendationListModel({
    required this.strategy,
    required this.items,
    this.seedCount,
  });

  final String strategy;
  final int? seedCount;
  final List<ProductModel> items;

  String get strategyBadgeLabel {
    switch (strategy) {
      case 'PGVECTOR_SEMANTIC':
        return 'Gợi ý ngữ nghĩa AI';
      case 'PERSONALIZED_PGVECTOR':
        return 'Cá nhân hóa AI';
      case 'PERSONALIZED_CATEGORY':
        return 'Theo sở thích của bạn';
      case 'CO_PURCHASE':
      case 'HYBRID_CO_PURCHASE':
        return 'Thường mua cùng nhau';
      case 'SHOP_SIMILAR_FALLBACK':
        return 'Cùng gian hàng & tương tự';
      case 'CATEGORY_ORIGIN_FALLBACK':
        return 'Cùng danh mục & vùng miền';
      case 'TRENDING_FALLBACK':
      default:
        return 'Đặc sản nổi bật';
    }
  }

  factory ProductRecommendationListModel.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    return ProductRecommendationListModel(
      strategy: json['strategy']?.toString() ?? 'TRENDING_FALLBACK',
      seedCount: (json['seedCount'] as num?)?.toInt(),
      items: rawItems is List
          ? rawItems
              .whereType<Map<String, dynamic>>()
              .map(ProductModel.fromJson)
              .toList()
          : const <ProductModel>[],
    );
  }
}

/// Paginated product list wrapper.
class PaginatedProducts {
  const PaginatedProducts({
    required this.items,
    required this.pagination,
  });

  final List<ProductModel> items;
  final ApiPagination pagination;
}

/// Product review item matching `ReviewResponseDto`.
class ProductReviewModel {
  const ProductReviewModel({
    required this.id,
    required this.userId,
    required this.productId,
    required this.orderItemId,
    required this.rating,
    required this.createdAt,
    this.userName,
    this.content,
    this.imageUrls = const <String>[],
    this.sellerReply,
    this.repliedAt,
  });

  final String id;
  final String userId;
  final String? userName;
  final String productId;
  final String orderItemId;
  final int rating;
  final String? content;
  final List<String> imageUrls;
  final String? sellerReply;
  final DateTime? repliedAt;
  final DateTime createdAt;

  factory ProductReviewModel.fromJson(Map<String, dynamic> json) {
    final rawImages = json['imageUrls'];
    return ProductReviewModel(
      id: json['id']?.toString() ?? '',
      userId: json['userId']?.toString() ?? '',
      userName: json['userName']?.toString(),
      productId: json['productId']?.toString() ?? '',
      orderItemId: json['orderItemId']?.toString() ?? '',
      rating: (json['rating'] as num?)?.toInt() ?? 5,
      content: json['content']?.toString(),
      imageUrls: rawImages is List
          ? rawImages.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
          : const <String>[],
      sellerReply: json['sellerReply']?.toString(),
      repliedAt: json['repliedAt'] != null
          ? DateTime.tryParse(json['repliedAt'].toString())
          : null,
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

/// Aggregated review summary matching `ProductReviewSummaryResponseDto`.
class ProductReviewSummary {
  const ProductReviewSummary({
    required this.averageRating,
    required this.totalReviews,
    required this.distribution,
    required this.items,
    required this.total,
    required this.page,
    required this.limit,
  });

  final double averageRating;
  final int totalReviews;
  final Map<int, int> distribution;
  final List<ProductReviewModel> items;
  final int total;
  final int page;
  final int limit;

  factory ProductReviewSummary.fromJson(Map<String, dynamic> json) {
    final rawDist = json['distribution'];
    final dist = <int, int>{1: 0, 2: 0, 3: 0, 4: 0, 5: 0};
    if (rawDist is Map) {
      for (final star in [1, 2, 3, 4, 5]) {
        final value = rawDist[star] ?? rawDist['$star'];
        dist[star] = (value as num?)?.toInt() ?? 0;
      }
    }

    final rawItems = json['items'];
    return ProductReviewSummary(
      averageRating: (json['averageRating'] as num?)?.toDouble() ?? 0,
      totalReviews: (json['totalReviews'] as num?)?.toInt() ?? 0,
      distribution: dist,
      items: rawItems is List
          ? rawItems
              .whereType<Map<String, dynamic>>()
              .map(ProductReviewModel.fromJson)
              .toList()
          : const <ProductReviewModel>[],
      total: (json['total'] as num?)?.toInt() ?? 0,
      page: (json['page'] as num?)?.toInt() ?? 1,
      limit: (json['limit'] as num?)?.toInt() ?? 10,
    );
  }
}
