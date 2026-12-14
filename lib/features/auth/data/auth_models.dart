/// Authenticated user model matching `UserResponseDto` from `ocop-trust`.
class AuthUser {
  const AuthUser({
    required this.id,
    required this.email,
    required this.fullName,
    required this.role,
    this.username,
    this.phone,
    this.avatarUrl,
    this.bankName,
    this.bankAccountNumber,
    this.bankAccountName,
  });

  final String id;
  final String email;
  final String fullName;
  final String role;
  final String? username;
  final String? phone;
  final String? avatarUrl;
  final String? bankName;
  final String? bankAccountNumber;
  final String? bankAccountName;

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    return AuthUser(
      id: json['id']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      fullName: json['fullName']?.toString() ?? '',
      role: json['role']?.toString() ?? 'CONSUMER',
      username: json['username']?.toString(),
      phone: json['phone']?.toString(),
      avatarUrl: json['avatarUrl']?.toString(),
      bankName: json['bankName']?.toString(),
      bankAccountNumber: json['bankAccountNumber']?.toString(),
      bankAccountName: json['bankAccountName']?.toString(),
    );
  }
}

/// Token pair + user payload matching `AuthResponseDto` from `ocop-trust`.
class AuthTokenResponse {
  const AuthTokenResponse({
    required this.accessToken,
    required this.accessTokenExpires,
    required this.refreshToken,
    required this.refreshTokenExpires,
    required this.user,
  });

  final String accessToken;
  final int accessTokenExpires;
  final String refreshToken;
  final int refreshTokenExpires;
  final AuthUser user;

  factory AuthTokenResponse.fromJson(Map<String, dynamic> json) {
    return AuthTokenResponse(
      accessToken: json['accessToken']?.toString() ?? '',
      accessTokenExpires: (json['accessTokenExpires'] as num?)?.toInt() ?? 0,
      refreshToken: json['refreshToken']?.toString() ?? '',
      refreshTokenExpires: (json['refreshTokenExpires'] as num?)?.toInt() ?? 0,
      user: AuthUser.fromJson(
        (json['user'] as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
  }
}

/// Registration response supporting both direct token issuance and OTP verification.
class RegisterResult {
  const RegisterResult({
    required this.requiresEmailVerification,
    this.email,
    this.message,
    this.authResponse,
  });

  final bool requiresEmailVerification;
  final String? email;
  final String? message;
  final AuthTokenResponse? authResponse;

  factory RegisterResult.fromJson(Map<String, dynamic> json) {
    final requiresOtp = json['requiresEmailVerification'] == true;
    if (requiresOtp) {
      return RegisterResult(
        requiresEmailVerification: true,
        email: json['email']?.toString(),
        message: json['message']?.toString(),
      );
    }
    return RegisterResult(
      requiresEmailVerification: false,
      authResponse: AuthTokenResponse.fromJson(json),
    );
  }
}
