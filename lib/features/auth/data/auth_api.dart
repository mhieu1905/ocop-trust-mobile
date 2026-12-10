import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import 'auth_models.dart';

/// Auth API service wired directly to `ocop-trust` Token-based endpoints.
class AuthApi {
  AuthApi(this._apiClient);

  final ApiClient _apiClient;

  Future<AuthTokenResponse> login({
    required String email,
    required String password,
  }) async {
    final response = await _apiClient.post<AuthTokenResponse>(
      '/auth/login',
      data: <String, dynamic>{
        'email': email.trim(),
        'password': password,
      },
      parser: (raw) => AuthTokenResponse.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }

  Future<Map<String, dynamic>> register({
    required String fullName,
    required String email,
    required String password,
    String? phone,
  }) async {
    final response = await _apiClient.post<Map<String, dynamic>>(
      '/auth/register',
      data: <String, dynamic>{
        'fullName': fullName.trim(),
        'email': email.trim(),
        'password': password,
        if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
      },
      parser: (raw) => (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
    );
    return response.data;
  }

  Future<AuthUser> getMe() async {
    final response = await _apiClient.get<AuthUser>(
      '/auth/me',
      parser: (raw) => AuthUser.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }

  Future<void> logout({required String? refreshToken}) async {
    await _apiClient.post<Object?>(
      '/auth/logout',
      data: <String, dynamic>{
        if (refreshToken != null && refreshToken.isNotEmpty)
          'refreshToken': refreshToken,
      },
      parser: (raw) => raw,
    );
  }
}

final authApiProvider = Provider<AuthApi>((ref) {
  return AuthApi(ref.watch(apiClientProvider));
});
