/// Public storefront metadata matching `PublicShopDetailResponseDto` from `GET /shops/:id`.
class PublicShopDetailModel {
  const PublicShopDetailModel({
    required this.id,
    required this.name,
    required this.province,
    this.description,
    this.logoUrl,
    this.coverUrl,
    this.contactName,
    this.district,
    this.ward,
    this.detailAddress,
    this.followerCount = 0,
    this.totalProducts = 0,
    this.averageRating = 0,
    this.totalReviews = 0,
    this.createdAt,
  });

  final String id;
  final String name;
  final String? description;
  final String? logoUrl;
  final String? coverUrl;
  final String? contactName;
  final String province;
  final String? district;
  final String? ward;
  final String? detailAddress;
  final int followerCount;
  final int totalProducts;
  final double averageRating;
  final int totalReviews;
  final DateTime? createdAt;

  String get formattedLocation {
    final parts = <String>[
      if (ward != null && ward!.trim().isNotEmpty) ward!.trim(),
      if (district != null && district!.trim().isNotEmpty) district!.trim(),
      if (province.trim().isNotEmpty) province.trim(),
    ];
    return parts.isNotEmpty ? parts.join(', ') : 'Việt Nam';
  }

  factory PublicShopDetailModel.fromJson(Map<String, dynamic> json) {
    return PublicShopDetailModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString(),
      logoUrl: json['logoUrl']?.toString(),
      coverUrl: json['coverUrl']?.toString(),
      contactName: json['contactName']?.toString(),
      province: json['province']?.toString() ?? '',
      district: json['district']?.toString(),
      ward: json['ward']?.toString(),
      detailAddress: json['detailAddress']?.toString(),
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

/// Wishlisted OCOP product item returned by `GET /me/wishlist`.
class WishlistItemModel {
  const WishlistItemModel({
    required this.id,
    required this.productId,
    required this.name,
    required this.ocopStar,
    required this.originProvince,
    required this.minPrice,
    required this.shopId,
    this.mediaUrls = const <String>[],
    this.averageRating = 0,
    this.totalReviews = 0,
    this.shopName,
    this.wishlistedAt,
  });

  final String id;
  final String productId;
  final String name;
  final List<String> mediaUrls;
  final int ocopStar;
  final String originProvince;
  final double averageRating;
  final int totalReviews;
  final num minPrice;
  final String shopId;
  final String? shopName;
  final DateTime? wishlistedAt;

  String? get displayImageUrl =>
      mediaUrls.isNotEmpty ? mediaUrls.first : null;

  factory WishlistItemModel.fromJson(Map<String, dynamic> json) {
    final rawMedia = json['mediaUrls'];
    return WishlistItemModel(
      id: json['id']?.toString() ?? '',
      productId: json['productId']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      mediaUrls: rawMedia is List
          ? rawMedia
              .map((e) => e.toString())
              .where((e) => e.trim().isNotEmpty)
              .toList()
          : const <String>[],
      ocopStar: (json['ocopStar'] as num?)?.toInt() ?? 3,
      originProvince: json['originProvince']?.toString() ?? '',
      averageRating: (json['averageRating'] as num?)?.toDouble() ??
          double.tryParse('${json['averageRating']}') ??
          0,
      totalReviews: (json['totalReviews'] as num?)?.toInt() ?? 0,
      minPrice:
          (json['minPrice'] as num?) ?? num.tryParse('${json['minPrice']}') ?? 0,
      shopId: json['shopId']?.toString() ?? '',
      shopName: json['shopName']?.toString(),
      wishlistedAt: json['wishlistedAt'] != null
          ? DateTime.tryParse(json['wishlistedAt'].toString())
          : null,
    );
  }
}

/// Followed OCOP shop item returned by `GET /me/following-shops`.
class FollowedShopModel {
  const FollowedShopModel({
    required this.id,
    required this.shopId,
    required this.name,
    required this.province,
    this.logoUrl,
    this.coverUrl,
    this.followerCount = 0,
    this.followedAt,
  });

  final String id;
  final String shopId;
  final String name;
  final String? logoUrl;
  final String? coverUrl;
  final String province;
  final int followerCount;
  final DateTime? followedAt;

  factory FollowedShopModel.fromJson(Map<String, dynamic> json) {
    return FollowedShopModel(
      id: json['id']?.toString() ?? '',
      shopId: json['shopId']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      logoUrl: json['logoUrl']?.toString(),
      coverUrl: json['coverUrl']?.toString(),
      province: json['province']?.toString() ?? '',
      followerCount: (json['followerCount'] as num?)?.toInt() ?? 0,
      followedAt: json['followedAt'] != null
          ? DateTime.tryParse(json['followedAt'].toString())
          : null,
    );
  }
}
