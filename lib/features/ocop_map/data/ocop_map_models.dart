import 'dart:ui' as ui;

/// Parses lightweight SVG polygon path commands (`M`, `L`, `Z`) into a [ui.Path].
ui.Path parseSvgPolygonPath(String pathData) {
  final path = ui.Path();
  final tokenPattern = RegExp(r'([MLZmlz])|(-?\d+(?:\.\d+)?)');
  final matches = tokenPattern.allMatches(pathData).toList();
  String? command;
  var index = 0;

  double? nextNumber() {
    if (index >= matches.length) {
      return null;
    }
    final raw = matches[index].group(2);
    if (raw == null) {
      return null;
    }
    index++;
    return double.tryParse(raw);
  }

  while (index < matches.length) {
    final cmdToken = matches[index].group(1);
    if (cmdToken != null) {
      command = cmdToken;
      index++;
      if (command == 'Z' || command == 'z') {
        path.close();
      }
      continue;
    }

    if (command == 'M') {
      final x = nextNumber();
      final y = nextNumber();
      if (x != null && y != null) {
        path.moveTo(x, y);
        command = 'L';
      } else {
        index++;
      }
    } else if (command == 'L') {
      final x = nextNumber();
      final y = nextNumber();
      if (x != null && y != null) {
        path.lineTo(x, y);
      } else {
        index++;
      }
    } else {
      index++;
    }
  }

  return path;
}

/// Featured OCOP shop returned inside `OcopMapProvinceSummaryDto.featuredShops`.
class OcopMapFeaturedShopModel {
  const OcopMapFeaturedShopModel({
    required this.id,
    required this.name,
    required this.followerCount,
    this.logoUrl,
  });

  final String id;
  final String name;
  final String? logoUrl;
  final int followerCount;

  factory OcopMapFeaturedShopModel.fromJson(Map<String, dynamic> json) {
    return OcopMapFeaturedShopModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      logoUrl: json['logoUrl']?.toString(),
      followerCount: (json['followerCount'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Per-province OCOP statistics matching `OcopMapProvinceSummaryDto`.
class OcopMapProvinceSummaryModel {
  const OcopMapProvinceSummaryModel({
    required this.code,
    required this.name,
    required this.region,
    required this.totalProducts,
    required this.star3Count,
    required this.star4Count,
    required this.star5Count,
    required this.totalShops,
    this.featuredShops = const <OcopMapFeaturedShopModel>[],
  });

  final String code;
  final String name;
  final String region;
  final int totalProducts;
  final int star3Count;
  final int star4Count;
  final int star5Count;
  final int totalShops;
  final List<OcopMapFeaturedShopModel> featuredShops;

  String get regionLabel {
    switch (region.toUpperCase()) {
      case 'NORTH':
        return 'Miền Bắc';
      case 'CENTRAL':
        return 'Miền Trung';
      case 'SOUTH':
        return 'Miền Nam';
      default:
        return region;
    }
  }

  factory OcopMapProvinceSummaryModel.fromJson(Map<String, dynamic> json) {
    final rawShops = json['featuredShops'];
    return OcopMapProvinceSummaryModel(
      code: json['code']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      region: json['region']?.toString() ?? 'NORTH',
      totalProducts: (json['totalProducts'] as num?)?.toInt() ?? 0,
      star3Count: (json['star3Count'] as num?)?.toInt() ?? 0,
      star4Count: (json['star4Count'] as num?)?.toInt() ?? 0,
      star5Count: (json['star5Count'] as num?)?.toInt() ?? 0,
      totalShops: (json['totalShops'] as num?)?.toInt() ?? 0,
      featuredShops: rawShops is List
          ? rawShops
              .whereType<Map<String, dynamic>>()
              .map(OcopMapFeaturedShopModel.fromJson)
              .toList()
          : const <OcopMapFeaturedShopModel>[],
    );
  }
}

/// Nationwide totals matching `OcopMapTotalsDto`.
class OcopMapTotalsModel {
  const OcopMapTotalsModel({
    required this.totalProducts,
    required this.totalShops,
    required this.coveredProvinces,
    required this.star3Count,
    required this.star4Count,
    required this.star5Count,
  });

  final int totalProducts;
  final int totalShops;
  final int coveredProvinces;
  final int star3Count;
  final int star4Count;
  final int star5Count;

  factory OcopMapTotalsModel.fromJson(Map<String, dynamic> json) {
    return OcopMapTotalsModel(
      totalProducts: (json['totalProducts'] as num?)?.toInt() ?? 0,
      totalShops: (json['totalShops'] as num?)?.toInt() ?? 0,
      coveredProvinces: (json['coveredProvinces'] as num?)?.toInt() ?? 0,
      star3Count: (json['star3Count'] as num?)?.toInt() ?? 0,
      star4Count: (json['star4Count'] as num?)?.toInt() ?? 0,
      star5Count: (json['star5Count'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Full summary payload matching `OcopMapSummaryResponseDto`.
class OcopMapSummaryModel {
  const OcopMapSummaryModel({
    required this.totals,
    required this.provinces,
  });

  final OcopMapTotalsModel totals;
  final List<OcopMapProvinceSummaryModel> provinces;

  Map<String, OcopMapProvinceSummaryModel> get byCode =>
      <String, OcopMapProvinceSummaryModel>{
        for (final p in provinces) p.code: p,
      };

  factory OcopMapSummaryModel.fromJson(Map<String, dynamic> json) {
    final rawTotals = json['totals'];
    final rawProvinces = json['provinces'];
    return OcopMapSummaryModel(
      totals: OcopMapTotalsModel.fromJson(
        rawTotals is Map<String, dynamic>
            ? rawTotals
            : const <String, dynamic>{},
      ),
      provinces: rawProvinces is List
          ? rawProvinces
              .whereType<Map<String, dynamic>>()
              .map(OcopMapProvinceSummaryModel.fromJson)
              .toList()
          : const <OcopMapProvinceSummaryModel>[],
    );
  }
}
