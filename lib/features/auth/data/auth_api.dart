import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import 'auth_models.dart';

/// Auth API service wired directly to `ocop-trust` Token-based endpoints.
class AuthApi {
  AuthApi(this._apiClient);

  final ApiClient _apiClient;

  Future<AuthTokenResponse> login({
    required String login,
    required String password,
  }) async {
    final response = await _apiClient.post<AuthTokenResponse>(
      '/auth/login',
      data: <String, dynamic>{
        'login': login.trim(),
        'password': password,
      },
      parser: (raw) => AuthTokenResponse.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }

  Future<RegisterResult> register({
    required String username,
    required String fullName,
    required String email,
    required String password,
    String? phone,
  }) async {
    final response = await _apiClient.post<RegisterResult>(
      '/auth/register',
      data: <String, dynamic>{
        'username': username.trim(),
        'fullName': fullName.trim(),
        'email': email.trim(),
        'password': password,
        if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
      },
      parser: (raw) => RegisterResult.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }

  Future<AuthTokenResponse> verifyEmail({
    required String email,
    required String otp,
  }) async {
    final response = await _apiClient.post<AuthTokenResponse>(
      '/auth/verify-email',
      data: <String, dynamic>{
        'email': email.trim(),
        'otp': otp.trim(),
      },
      parser: (raw) => AuthTokenResponse.fromJson(
        (raw as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
    return response.data;
  }

  Future<String> resendVerificationOtp({required String email}) async {
    final response = await _apiClient.post<String>(
      '/auth/resend-verification-otp',
      data: <String, dynamic>{'email': email.trim()},
      parser: (raw) {
        if (raw is Map<String, dynamic> && raw['message'] != null) {
          return raw['message'].toString();
        }
        return 'Đã gửi lại mã OTP xác thực.';
      },
    );
    return response.data;
  }

  Future<String> forgotPassword({required String email}) async {
    final response = await _apiClient.post<String>(
      '/auth/forgot-password',
      data: <String, dynamic>{'email': email.trim()},
      parser: (raw) {
        if (raw is Map<String, dynamic> && raw['message'] != null) {
          return raw['message'].toString();
        }
        return 'Nếu email tồn tại trong hệ thống, mã OTP đặt lại mật khẩu đã được gửi.';
      },
    );
    return response.data;
  }

  Future<String> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  }) async {
    final response = await _apiClient.post<String>(
      '/auth/reset-password',
      data: <String, dynamic>{
        'email': email.trim(),
        'otp': otp.trim(),
        'newPassword': newPassword,
      },
      parser: (raw) {
        if (raw is Map<String, dynamic> && raw['message'] != null) {
          return raw['message'].toString();
        }
        return 'Đặt lại mật khẩu thành công. Vui lòng đăng nhập lại.';
      },
    );
    return response.data;
  }

  Future<String> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final response = await _apiClient.patch<String>(
      '/auth/change-password',
      data: <String, dynamic>{
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      },
      parser: (raw) {
        if (raw is Map<String, dynamic> && raw['message'] != null) {
          return raw['message'].toString();
        }
        return 'Đổi mật khẩu thành công. Vui lòng đăng nhập lại.';
      },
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
