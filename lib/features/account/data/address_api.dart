import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../auth/presentation/auth_controller.dart';
import 'address_models.dart';

/// Address book API service wired to `/me/addresses`.
class AddressApi {
  AddressApi(this._apiClient);

  final ApiClient _apiClient;

  Future<List<UserAddressModel>> getAddresses() async {
    final response = await _apiClient.get<List<UserAddressModel>>(
      '/me/addresses',
      parser: (raw) {
        if (raw is List) {
          return raw
              .whereType<Map<String, dynamic>>()
              .map(UserAddressModel.fromJson)
              .toList();
        }
        return const <UserAddressModel>[];
      },
    );
    return response.data;
  }

  Future<UserAddressModel> createAddress({
    required String recipientName,
    required String phone,
    required String province,
    required String district,
    required String ward,
    required String street,
    String? provinceId,
    String? wardId,
    bool isDefault = false,
  }) async {
    final response = await _apiClient.post<UserAddressModel>(
      '/me/addresses',
      data: <String, dynamic>{
        'recipientName': recipientName.trim(),
        'phone': phone.trim(),
        if (provinceId != null && provinceId.isNotEmpty)
          'provinceId': provinceId,
        if (wardId != null && wardId.isNotEmpty) 'wardId': wardId,
        'province': province.trim(),
        'district': district.trim(),
        'ward': ward.trim(),
        'street': street.trim(),
        'isDefault': isDefault,
      },
      parser: (raw) => UserAddressModel.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }

  Future<UserAddressModel> updateAddress(
    String id, {
    String? recipientName,
    String? phone,
    String? provinceId,
    String? wardId,
    String? province,
    String? district,
    String? ward,
    String? street,
    bool? isDefault,
  }) async {
    final response = await _apiClient.patch<UserAddressModel>(
      '/me/addresses/$id',
      data: <String, dynamic>{
        if (recipientName != null) 'recipientName': recipientName.trim(),
        if (phone != null) 'phone': phone.trim(),
        if (provinceId != null && provinceId.isNotEmpty)
          'provinceId': provinceId,
        if (wardId != null && wardId.isNotEmpty) 'wardId': wardId,
        if (province != null) 'province': province.trim(),
        if (district != null) 'district': district.trim(),
        if (ward != null) 'ward': ward.trim(),
        if (street != null) 'street': street.trim(),
        if (isDefault != null) 'isDefault': isDefault,
      },
      parser: (raw) => UserAddressModel.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }

  Future<void> deleteAddress(String id) async {
    await _apiClient.delete<Object?>(
      '/me/addresses/$id',
      parser: (raw) => raw,
    );
  }
}

final addressApiProvider = Provider<AddressApi>((ref) {
  return AddressApi(ref.watch(apiClientProvider));
});

/// Fetches delivery addresses for the currently authenticated user.
final addressesProvider = FutureProvider<List<UserAddressModel>>((ref) async {
  final authState = ref.watch(authControllerProvider);
  if (!authState.isAuthenticated) {
    return const <UserAddressModel>[];
  }
  return ref.watch(addressApiProvider).getAddresses();
});
