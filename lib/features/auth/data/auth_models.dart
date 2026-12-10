/// Authenticated user model matching `UserResponseDto` from `ocop-trust`.
class AuthUser {
  const AuthUser({
    required this.id,
    required this.email,
    required this.fullName,
    required this.role,
    this.phone,
    this.avatarUrl,
  });

  final String id;
  final String email;
  final String fullName;
  final String role;
  final String? phone;
  final String? avatarUrl;

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    return AuthUser(
      id: json['id']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      fullName: json['fullName']?.toString() ?? '',
      role: json['role']?.toString() ?? 'CONSUMER',
      phone: json['phone']?.toString(),
      avatarUrl: json['avatarUrl']?.toString(),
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
