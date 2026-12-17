import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/storage/token_storage.dart';
import '../data/auth_api.dart';
import '../data/auth_models.dart';

/// Outcome returned by [AuthController.register].
class RegisterActionOutcome {
  const RegisterActionOutcome({
    required this.success,
    this.requiresEmailVerification = false,
    this.email,
  });

  final bool success;
  final bool requiresEmailVerification;
  final String? email;
}

/// Immutable authentication state for the mobile application.
class AuthState {
  const AuthState({
    this.user,
    this.isInitialized = false,
    this.isLoading = false,
    this.errorMessage,
  });

  final AuthUser? user;
  final bool isInitialized;
  final bool isLoading;
  final String? errorMessage;

  bool get isAuthenticated => user != null;

  AuthState copyWith({
    AuthUser? user,
    bool clearUser = false,
    bool? isInitialized,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AuthState(
      user: clearUser ? null : (user ?? this.user),
      isInitialized: isInitialized ?? this.isInitialized,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Manages Token-based login, registration, OTP verification, session bootstrap, and logout.
class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    ref.listen<int>(sessionExpiredCounterProvider, (_, __) {
      state = const AuthState(isInitialized: true);
    });

    Future.microtask(restoreSession);
    return const AuthState();
  }

  void clearError() {
    if (state.errorMessage != null) {
      state = state.copyWith(clearError: true);
    }
  }

  Future<void> restoreSession() async {
    final tokenStorage = ref.read(tokenStorageProvider);
    final accessToken = await tokenStorage.getAccessToken();
    final refreshToken = await tokenStorage.getRefreshToken();

    if ((accessToken == null || accessToken.isEmpty) &&
        (refreshToken == null || refreshToken.isEmpty)) {
      state = const AuthState(isInitialized: true);
      return;
    }

    try {
      final user = await ref.read(authApiProvider).getMe();
      state = AuthState(user: user, isInitialized: true);
    } catch (_) {
      await tokenStorage.clearTokens();
      state = const AuthState(isInitialized: true);
    }
  }

  Future<bool> login({
    required String login,
    required String password,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final result = await ref.read(authApiProvider).login(
            login: login,
            password: password,
          );

      await ref.read(tokenStorageProvider).saveTokens(
            accessToken: result.accessToken,
            refreshToken: result.refreshToken,
          );

      state = AuthState(user: result.user, isInitialized: true);
      return true;
    } on ApiException catch (error) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: error.message,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Đăng nhập thất bại. Vui lòng thử lại.',
      );
      return false;
    }
  }

  Future<RegisterActionOutcome> register({
    required String username,
    required String fullName,
    required String email,
    required String password,
    String? phone,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final result = await ref.read(authApiProvider).register(
            username: username,
            fullName: fullName,
            email: email,
            password: password,
            phone: phone,
          );

      if (result.requiresEmailVerification) {
        state = state.copyWith(isLoading: false, clearError: true);
        return RegisterActionOutcome(
          success: true,
          requiresEmailVerification: true,
          email: result.email ?? email.trim(),
        );
      }

      final auth = result.authResponse;
      if (auth != null) {
        await ref.read(tokenStorageProvider).saveTokens(
              accessToken: auth.accessToken,
              refreshToken: auth.refreshToken,
            );
        state = AuthState(user: auth.user, isInitialized: true);
      } else {
        state = state.copyWith(isLoading: false);
      }
      return const RegisterActionOutcome(success: true);
    } on ApiException catch (error) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: error.message,
      );
      return const RegisterActionOutcome(success: false);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Đăng ký thất bại. Vui lòng thử lại.',
      );
      return const RegisterActionOutcome(success: false);
    }
  }

  Future<bool> verifyEmail({
    required String email,
    required String otp,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final result = await ref.read(authApiProvider).verifyEmail(
            email: email,
            otp: otp,
          );

      await ref.read(tokenStorageProvider).saveTokens(
            accessToken: result.accessToken,
            refreshToken: result.refreshToken,
          );

      state = AuthState(user: result.user, isInitialized: true);
      return true;
    } on ApiException catch (error) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: error.message,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Xác thực OTP thất bại. Vui lòng kiểm tra lại mã.',
      );
      return false;
    }
  }

  Future<String?> resendVerificationOtp({required String email}) async {
    try {
      return await ref.read(authApiProvider).resendVerificationOtp(
            email: email,
          );
    } on ApiException catch (error) {
      state = state.copyWith(errorMessage: error.message);
      return null;
    } catch (_) {
      state = state.copyWith(
        errorMessage: 'Không thể gửi lại mã OTP lúc này.',
      );
      return null;
    }
  }

  Future<String?> forgotPassword({required String email}) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final message = await ref.read(authApiProvider).forgotPassword(
            email: email,
          );
      state = state.copyWith(isLoading: false, clearError: true);
      return message;
    } on ApiException catch (error) {
      state = state.copyWith(isLoading: false, errorMessage: error.message);
      return null;
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Không thể gửi mã OTP đặt lại mật khẩu. Vui lòng thử lại.',
      );
      return null;
    }
  }

  Future<String?> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final message = await ref.read(authApiProvider).resetPassword(
            email: email,
            otp: otp,
            newPassword: newPassword,
          );
      state = state.copyWith(isLoading: false, clearError: true);
      return message;
    } on ApiException catch (error) {
      state = state.copyWith(isLoading: false, errorMessage: error.message);
      return null;
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Đặt lại mật khẩu thất bại. Vui lòng kiểm tra lại mã OTP.',
      );
      return null;
    }
  }

  Future<String?> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final message = await ref.read(authApiProvider).changePassword(
            currentPassword: currentPassword,
            newPassword: newPassword,
          );
      // Backend revokes all sessions upon password change; clear local credentials.
      await ref.read(tokenStorageProvider).clearTokens();
      state = const AuthState(isInitialized: true);
      return message;
    } on ApiException catch (error) {
      state = state.copyWith(isLoading: false, errorMessage: error.message);
      return null;
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Không thể đổi mật khẩu lúc này. Vui lòng thử lại.',
      );
      return null;
    }
  }

  Future<void> logout() async {
    final tokenStorage = ref.read(tokenStorageProvider);
    final refreshToken = await tokenStorage.getRefreshToken();
    try {
      await ref.read(authApiProvider).logout(refreshToken: refreshToken);
    } catch (_) {
      // Clear local credentials even if network logout fails.
    } finally {
      await tokenStorage.clearTokens();
      state = const AuthState(isInitialized: true);
    }
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);
