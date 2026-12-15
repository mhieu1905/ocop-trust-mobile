import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../auth/data/auth_models.dart';

/// User profile API wired to `GET /me` and `PATCH /me`.
class ProfileApi {
  ProfileApi(this._apiClient);

  final ApiClient _apiClient;

  Future<AuthUser> getProfile() async {
    final response = await _apiClient.get<AuthUser>(
      '/me',
      parser: (raw) => AuthUser.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }

  Future<AuthUser> updateProfile({
    String? fullName,
    String? phone,
    String? avatarMediaId,
    String? bankName,
    String? bankAccountNumber,
    String? bankAccountName,
  }) async {
    final response = await _apiClient.patch<AuthUser>(
      '/me',
      data: <String, dynamic>{
        if (fullName != null && fullName.trim().isNotEmpty)
          'fullName': fullName.trim(),
        if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
        if (avatarMediaId != null && avatarMediaId.isNotEmpty)
          'avatarMediaId': avatarMediaId,
        if (bankName != null) 'bankName': bankName.trim(),
        if (bankAccountNumber != null)
          'bankAccountNumber': bankAccountNumber.trim(),
        if (bankAccountName != null) 'bankAccountName': bankAccountName.trim(),
      },
      parser: (raw) => AuthUser.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }
}

final profileApiProvider = Provider<ProfileApi>((ref) {
  return ProfileApi(ref.watch(apiClientProvider));
});
