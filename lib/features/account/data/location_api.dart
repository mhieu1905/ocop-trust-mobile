import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';

/// Vietnam province item matching `ProvinceDto` from `GET /locations/provinces`.
class LocationProvinceModel {
  const LocationProvinceModel({
    required this.id,
    required this.name,
    this.vtpId = 0,
    this.vtpCode,
  });

  final String id;
  final String name;
  final int vtpId;
  final String? vtpCode;

  factory LocationProvinceModel.fromJson(Map<String, dynamic> json) {
    return LocationProvinceModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      vtpId: (json['vtpId'] as num?)?.toInt() ?? 0,
      vtpCode: json['vtpCode']?.toString(),
    );
  }
}

/// Vietnam ward item matching `WardDto` from `GET /locations/wards?provinceId=...`.
class LocationWardModel {
  const LocationWardModel({
    required this.id,
    required this.provinceId,
    required this.name,
    this.vtpId = 0,
  });

  final String id;
  final String provinceId;
  final String name;
  final int vtpId;

  factory LocationWardModel.fromJson(Map<String, dynamic> json) {
    return LocationWardModel(
      id: json['id']?.toString() ?? '',
      provinceId: json['provinceId']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      vtpId: (json['vtpId'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Public administrative location API for Vietnam 2-tier Province -> Ward selection.
class LocationApi {
  LocationApi(this._apiClient);

  final ApiClient _apiClient;

  Future<List<LocationProvinceModel>> getProvinces() async {
    final response = await _apiClient.get<List<LocationProvinceModel>>(
      '/locations/provinces',
      parser: (raw) {
        if (raw is List) {
          return raw
              .whereType<Map<String, dynamic>>()
              .map(LocationProvinceModel.fromJson)
              .toList();
        }
        return const <LocationProvinceModel>[];
      },
    );
    return response.data;
  }

  Future<List<LocationWardModel>> getWardsByProvince(String provinceId) async {
    final response = await _apiClient.get<List<LocationWardModel>>(
      '/locations/wards',
      queryParameters: <String, dynamic>{'provinceId': provinceId},
      parser: (raw) {
        if (raw is List) {
          return raw
              .whereType<Map<String, dynamic>>()
              .map(LocationWardModel.fromJson)
              .toList();
        }
        return const <LocationWardModel>[];
      },
    );
    return response.data;
  }
}

final locationApiProvider = Provider<LocationApi>((ref) {
  return LocationApi(ref.watch(apiClientProvider));
});

/// Cached list of all active Vietnam provinces.
final provincesProvider =
    FutureProvider<List<LocationProvinceModel>>((ref) async {
  return ref.watch(locationApiProvider).getProvinces();
});

/// Cached list of wards for a selected province UUID.
final wardsByProvinceProvider =
    FutureProvider.family<List<LocationWardModel>, String>(
  (ref, provinceId) async {
    if (provinceId.isEmpty) {
      return const <LocationWardModel>[];
    }
    return ref.watch(locationApiProvider).getWardsByProvince(provinceId);
  },
);
