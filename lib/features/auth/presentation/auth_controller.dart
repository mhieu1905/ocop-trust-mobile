import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/storage/token_storage.dart';
import '../data/auth_api.dart';
import '../data/auth_models.dart';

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

/// Manages Token-based login, session bootstrap, and logout.
class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    ref.listen<int>(sessionExpiredCounterProvider, (_, __) {
      state = const AuthState(isInitialized: true);
    });

    Future.microtask(restoreSession);
    return const AuthState();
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
    required String email,
    required String password,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final result = await ref.read(authApiProvider).login(
            email: email,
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
