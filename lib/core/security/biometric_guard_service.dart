import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

/// Result of attempting to toggle or verify biometric protection.
class BiometricActionResult {
  const BiometricActionResult({
    required this.success,
    this.message,
  });

  final bool success;
  final String? message;
}

/// Manages optional biometric verification (Fingerprint / Face ID) for sensitive
/// consumer actions such as updating refund bank accounts or changing passwords.
class BiometricGuardService {
  BiometricGuardService({
    LocalAuthentication? localAuth,
    FlutterSecureStorage? storage,
  })  : _localAuth = localAuth ?? LocalAuthentication(),
        _storage = storage ?? const FlutterSecureStorage();

  static const String _enabledKey = 'ocop_biometric_guard_enabled_v1';

  final LocalAuthentication _localAuth;
  final FlutterSecureStorage _storage;

  Future<bool> isEnabled() async {
    try {
      return (await _storage.read(key: _enabledKey)) == 'true';
    } catch (_) {
      return false;
    }
  }

  Future<void> setEnabled(bool enabled) async {
    if (enabled) {
      await _storage.write(key: _enabledKey, value: 'true');
    } else {
      await _storage.delete(key: _enabledKey);
    }
  }

  Future<bool> isDeviceCapable() async {
    try {
      final supported = await _localAuth.isDeviceSupported();
      final canCheck = await _localAuth.canCheckBiometrics;
      return supported || canCheck;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<BiometricActionResult> authenticate({
    required String localizedReason,
  }) async {
    final capable = await isDeviceCapable();
    if (!capable) {
      return const BiometricActionResult(
        success: false,
        message: 'Thiết bị chưa hỗ trợ hoặc chưa thiết lập vân tay / Face ID.',
      );
    }

    try {
      final passed = await _localAuth.authenticate(
        localizedReason: localizedReason,
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: false,
        ),
      );
      return BiometricActionResult(
        success: passed,
        message: passed ? null : 'Xác thực sinh trắc học đã bị hủy.',
      );
    } on PlatformException catch (error) {
      return BiometricActionResult(
        success: false,
        message: error.message?.isNotEmpty == true
            ? error.message
            : 'Không thể xác thực sinh trắc học lúc này.',
      );
    } catch (_) {
      return const BiometricActionResult(
        success: false,
        message: 'Không thể xác thực sinh trắc học lúc này.',
      );
    }
  }

  /// Prompts for biometric verification only when the user has enabled the guard.
  Future<BiometricActionResult> verifySensitiveActionIfEnabled({
    required String localizedReason,
  }) async {
    final enabled = await isEnabled();
    if (!enabled) {
      return const BiometricActionResult(success: true);
    }
    return authenticate(localizedReason: localizedReason);
  }
}

final biometricGuardServiceProvider = Provider<BiometricGuardService>((ref) {
  return BiometricGuardService();
});

/// Riverpod controller exposing whether biometric protection is active.
class BiometricGuardController extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    return ref.watch(biometricGuardServiceProvider).isEnabled();
  }

  Future<BiometricActionResult> setGuardEnabled(bool enable) async {
    final service = ref.read(biometricGuardServiceProvider);
    final authResult = await service.authenticate(
      localizedReason: enable
          ? 'Xác thực vân tay / Face ID để bật bảo vệ sinh trắc học'
          : 'Xác thực vân tay / Face ID để tắt bảo vệ sinh trắc học',
    );
    if (!authResult.success) {
      return authResult;
    }

    await service.setEnabled(enable);
    state = AsyncValue.data(enable);
    return BiometricActionResult(
      success: true,
      message: enable
          ? 'Đã bật bảo vệ sinh trắc học cho thao tác nhạy cảm.'
          : 'Đã tắt bảo vệ sinh trắc học.',
    );
  }
}

final biometricGuardControllerProvider =
    AsyncNotifierProvider<BiometricGuardController, bool>(
  BiometricGuardController.new,
);
